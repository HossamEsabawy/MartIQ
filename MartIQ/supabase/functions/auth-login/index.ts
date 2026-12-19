var MAX_BODY_BYTES = 4096;
var MAX_DRAIN_BYTES = 4 * 1024 * 1024;
var MAX_EMAIL_BYTES = 254;
var MAX_PASSWORD_BYTES = 1024;
var READ_DEADLINE_MS = 5e3;
var MAX_LOCK_SECONDS = 3600;
var encoder = new TextEncoder();
var RequestError = class extends Error {
  status;
  constructor(status) {
    super(`request_${status}`);
    this.status = status;
  }
};
function json(status, body, extra = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "no-store",
      ...extra
    }
  });
}
function busy() {
  return json(
    503,
    { code: "temporarily_unavailable", message: "\u0627\u0644\u062F\u062E\u0648\u0644 \u0645\u0634 \u0645\u062A\u0627\u062D \u062F\u0644\u0648\u0642\u062A\u064A\u060C \u062C\u0631\u0628 \u062A\u0627\u0646\u064A \u0628\u0639\u062F \u0634\u0648\u064A\u0629" },
    { "retry-after": "3" }
  );
}
function locked(seconds) {
  if (!Number.isInteger(seconds) || seconds < 1 || seconds > MAX_LOCK_SECONDS) return busy();
  const minutes = Math.ceil(seconds / 60);
  return json(
    429,
    {
      code: "login_locked",
      message: minutes === 1 ? "\u062D\u0627\u0648\u0644 \u062A\u0627\u0646\u064A \u0628\u0639\u062F \u062F\u0642\u064A\u0642\u0629" : `\u062D\u0627\u0648\u0644 \u062A\u0627\u0646\u064A \u0628\u0639\u062F ${minutes} \u062F\u0642\u064A\u0642\u0629`,
      remaining_seconds: seconds
    },
    { "retry-after": String(seconds) }
  );
}
function badRequest() {
  return json(400, { code: "invalid_request", message: "\u0631\u0627\u062C\u0639 \u0627\u0644\u0625\u064A\u0645\u064A\u0644 \u0648\u0643\u0644\u0645\u0629 \u0627\u0644\u0645\u0631\u0648\u0631" });
}
async function drainBody(request, declared) {
  if (!request.body) return;
  const reader = request.body.getReader();
  const budget = Math.min(Number.isFinite(declared) ? declared : MAX_DRAIN_BYTES, MAX_DRAIN_BYTES);
  let timer;
  const deadline = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new RequestError(408)), READ_DEADLINE_MS);
  });
  let seen = 0;
  try {
    while (seen < budget) {
      const { value, done } = await Promise.race([reader.read(), deadline]);
      if (done) break;
      seen += value.length;
    }
  } catch {
  } finally {
    if (timer !== void 0) clearTimeout(timer);
    try {
      reader.releaseLock();
    } catch {
    }
  }
}
async function readBody(request) {
  const declared = Number(request.headers.get("content-length"));
  if (Number.isFinite(declared) && declared > MAX_BODY_BYTES) {
    await drainBody(request, declared);
    throw new RequestError(413);
  }
  if (!request.body) throw new RequestError(400);
  const reader = request.body.getReader();
  const buffer = new Uint8Array(MAX_BODY_BYTES);
  let length = 0;
  let timer;
  const deadline = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new RequestError(408)), READ_DEADLINE_MS);
  });
  try {
    while (true) {
      const { value, done } = await Promise.race([reader.read(), deadline]);
      if (done) return buffer.slice(0, length);
      if (length + value.length > MAX_BODY_BYTES) throw new RequestError(413);
      buffer.set(value, length);
      length += value.length;
    }
  } catch (error) {
    void reader.cancel().catch(() => {
    });
    throw error;
  } finally {
    if (timer !== void 0) clearTimeout(timer);
    try {
      reader.releaseLock();
    } catch {
    }
  }
}
var ALLOWED_KEYS = /* @__PURE__ */ new Set(["email", "password"]);
function parseCredentials(text) {
  let i = 0;
  const fail = () => {
    throw new RequestError(400);
  };
  const skipSpace = () => {
    while (i < text.length) {
      const c = text[i];
      if (c === " " || c === "\n" || c === "\r" || c === "	") i++;
      else break;
    }
  };
  const readString = () => {
    if (text[i] !== '"') fail();
    const start = i;
    i++;
    while (i < text.length) {
      const c = text[i];
      if (c === "\\") {
        i += 2;
        continue;
      }
      if (c === '"') {
        i++;
        return JSON.parse(text.slice(start, i));
      }
      i++;
    }
    return fail();
  };
  skipSpace();
  if (text[i] !== "{") fail();
  i++;
  skipSpace();
  const out = {};
  if (text[i] === "}") {
    i++;
  } else {
    while (true) {
      skipSpace();
      const key = readString();
      if (!ALLOWED_KEYS.has(key)) fail();
      if (Object.hasOwn(out, key)) fail();
      skipSpace();
      if (text[i] !== ":") fail();
      i++;
      skipSpace();
      const value = readString();
      out[key] = value;
      skipSpace();
      if (text[i] === ",") {
        i++;
        continue;
      }
      if (text[i] === "}") {
        i++;
        break;
      }
      fail();
    }
  }
  skipSpace();
  if (i !== text.length) fail();
  if (typeof out.email !== "string" || typeof out.password !== "string") fail();
  return { email: out.email, password: out.password };
}
function isInvisible(cp) {
  return cp === 173 || cp >= 8203 && cp <= 8207 || cp >= 8234 && cp <= 8238 || cp >= 8288 && cp <= 8292 || cp >= 8294 && cp <= 8297 || cp === 65279 || cp >= 119155 && cp <= 119162 || cp >= 917504 && cp <= 917631;
}
function normalizeEmail(raw) {
  const email = raw.trim();
  if (!email) throw new RequestError(400);
  if (encoder.encode(email).length > MAX_EMAIL_BYTES) throw new RequestError(400);
  let at = -1;
  let index = 0;
  for (const char of email) {
    const cp = char.codePointAt(0);
    if (cp <= 31 || cp >= 127 && cp <= 159) throw new RequestError(400);
    if (cp >= 55296 && cp <= 57343) throw new RequestError(400);
    if (isInvisible(cp)) throw new RequestError(400);
    if (/\s/.test(char)) throw new RequestError(400);
    if (cp === 64) {
      if (at !== -1) throw new RequestError(400);
      at = index;
    } else if (cp > 127 && char.toLowerCase() !== char) {
      throw new RequestError(400);
    }
    index += char.length;
  }
  if (at < 1 || at === email.length - 1) throw new RequestError(400);
  return email;
}
function normalizePassword(raw) {
  if (!raw.length) throw new RequestError(400);
  if (encoder.encode(raw).length > MAX_PASSWORD_BYTES) throw new RequestError(400);
  if (raw.includes("\0")) throw new RequestError(400);
  return raw;
}
var IPV4 = /^(?:\d{1,3}\.){3}\d{1,3}$/;
var IPV6 = /^[0-9a-fA-F:.]{2,45}$/;
function looksLikeIp(value) {
  if (IPV4.test(value)) return true;
  return value.includes(":") && IPV6.test(value);
}
function clientIp(request) {
  // cf-connecting-ip and x-real-ip are client-settable in this deployment: a caller can
  // rotate them on every request and the cross-account IP throttle never sees the same
  // value twice. Only the right-most x-forwarded-for entry is used, because that is the
  // one the platform's own edge appends; anything to its left came from the caller.
  const forwarded = request.headers.get("x-forwarded-for");
  if (forwarded) {
    const parts = forwarded.split(",").map((part) => part.trim());
    for (let i = parts.length - 1; i >= 0; i -= 1) {
      if (parts[i] && looksLikeIp(parts[i])) return parts[i];
    }
  }
  return null;
}
function handler(settings) {
  const log2 = settings.log ?? (() => {
  });
  return async (request) => {
    if (request.method !== "POST") {
      return json(405, { code: "method_not_allowed" }, { allow: "POST" });
    }
    if ((request.headers.get("content-type") ?? "").split(";")[0].trim().toLowerCase() !== "application/json") {
      return json(415, { code: "invalid_content_type" });
    }
    let email;
    let password;
    try {
      const body = await readBody(request);
      const text = new TextDecoder("utf-8", { fatal: true }).decode(body);
      const credentials = parseCredentials(text);
      email = normalizeEmail(credentials.email);
      password = normalizePassword(credentials.password);
    } catch (error) {
      if (error instanceof RequestError) {
        if (error.status === 413) {
          log2("rejected_body_too_large");
          return json(413, { code: "payload_too_large", message: "\u0627\u0644\u0637\u0644\u0628 \u0643\u0628\u064A\u0631" });
        }
        if (error.status === 408) {
          log2("rejected_body_timeout");
          return json(408, { code: "request_timeout", message: "\u0627\u0644\u0637\u0644\u0628 \u0627\u062A\u0623\u062E\u0631" });
        }
        return badRequest();
      }
      log2("rejected_unreadable_body");
      return badRequest();
    }
    const ip = clientIp(request);
    if (ip === null) log2("ip_missing");
    let reservation;
    try {
      reservation = await settings.rpc("martiq_login_reserve", { p_email: email, p_ip: ip });
    } catch {
      log2("reserve_failed");
      return busy();
    }
    if (reservation.result === "locked") return locked(Number(reservation.remaining_seconds));
    if (reservation.result === "blocked_ip") {
      log2("ip_blocked");
      return locked(Number(reservation.remaining_seconds));
    }
    if (reservation.result !== "admitted" || typeof reservation.id !== "string") return busy();
    const id = reservation.id;
    let result = busy();
    let outcome = "unavailable";
    try {
      const response = await settings.auth(email, password);
      const data = await response.json();
      if (response.ok && typeof data?.access_token === "string" && typeof data?.refresh_token === "string") {
        outcome = "success";
        result = json(200, {
          access_token: data.access_token,
          refresh_token: data.refresh_token,
          token_type: "bearer",
          expires_in: data.expires_in
        });
      } else if (response.status === 400 && data?.error_code === "invalid_credentials") {
        outcome = "failure";
        result = json(400, { code: "invalid_credentials", message: "\u0627\u0644\u0625\u064A\u0645\u064A\u0644 \u0623\u0648 \u0643\u0644\u0645\u0629 \u0627\u0644\u0645\u0631\u0648\u0631 \u063A\u0644\u0637" });
      } else if ([400, 403].includes(response.status) && data?.error_code === "email_not_confirmed") {
        result = json(403, { code: "email_not_confirmed", message: "\u0644\u0627\u0632\u0645 \u062A\u0623\u0643\u062F \u0625\u064A\u0645\u064A\u0644\u0643 \u0627\u0644\u0623\u0648\u0644" });
      } else if (response.status === 429) {
        log2("upstream_rate_limited");
        result = json(503, { code: "upstream_rate_limit", message: "\u0627\u0644\u062F\u062E\u0648\u0644 \u0645\u0634 \u0645\u062A\u0627\u062D \u062F\u0644\u0648\u0642\u062A\u064A\u060C \u062C\u0631\u0628 \u062A\u0627\u0646\u064A \u0628\u0639\u062F \u0634\u0648\u064A\u0629" });
      } else {
        log2("upstream_unexpected", { status: response.status });
      }
    } catch {
      log2("upstream_unreachable");
    }
    let finished = null;
    try {
      finished = await settings.rpc("martiq_login_finish", { p_id: id, p_outcome: outcome });
    } catch {
      log2("finish_failed", { outcome });
    }
    if (outcome === "success") {
      if (finished?.result !== "finished") log2("success_not_recorded");
      return result;
    }
    if (finished?.result !== "finished") {
      return busy();
    }
    return result;
  };
}

// ../../downloads/martiq-auth-login/supabase/functions/auth-login/index.ts
function log(event, fields = {}) {
  try {
    console.error(JSON.stringify({ event, ...fields, at: (/* @__PURE__ */ new Date()).toISOString() }));
  } catch {
  }
}
function pickKey(jsonVar, legacyVar) {
  const raw = Deno.env.get(jsonVar);
  if (raw) {
    try {
      const parsed = JSON.parse(raw);
      const first = (parsed && parsed.default) ?? (parsed && Object.values(parsed)[0]);
      if (typeof first === "string" && first.length > 0) return first;
    } catch (_) { /* fall back to legacy */ }
  }
  return Deno.env.get(legacyVar);
}

Deno.serve(async (request) => {
  try {
    const url = Deno.env.get("SUPABASE_URL");
    const service = pickKey("SUPABASE_SECRET_KEYS", "SUPABASE_SERVICE_ROLE_KEY");
    const anon = pickKey("SUPABASE_PUBLISHABLE_KEYS", "SUPABASE_ANON_KEY");
    if (!url || !service || !anon) {
      log("config_missing");
      return busy();
    }
    return await handler({
      log,
      rpc: async (name, args) => {
        const result = await fetch(`${url}/rest/v1/rpc/${name}`, {
          method: "POST",
          headers: {
            apikey: service,
            authorization: `Bearer ${service}`,
            "content-type": "application/json"
          },
          body: JSON.stringify(args),
          signal: AbortSignal.timeout(5e3),
          redirect: "error"
        });
        if (!result.ok) throw new Error(`rpc_${result.status}`);
        return await result.json();
      },
      auth: (email, password) => fetch(`${url}/auth/v1/token?grant_type=password`, {
        method: "POST",
        headers: {
          apikey: anon,
          "content-type": "application/json"
        },
        body: JSON.stringify({ email, password }),
        signal: AbortSignal.timeout(8e3),
        redirect: "error"
      })
    })(request);
  } catch {
    log("unhandled");
    return busy();
  }
});
