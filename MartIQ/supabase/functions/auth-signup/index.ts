// MartIQ — auth-signup
// Public registration endpoint that never reveals whether an email already has an account.
// Responses depend only on input validity and invite state, never on account existence.
// Compatible with Supabase Auth "disable signup": users are created through the admin API,
// then the confirmation email is sent with /auth/v1/resend (uniform 200 for every email).

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";

function pickKey(jsonVar: string, legacyVar: string): string {
  const raw = Deno.env.get(jsonVar);
  if (raw) {
    try {
      const parsed = JSON.parse(raw);
      const first = parsed?.default ?? Object.values(parsed ?? {})[0];
      if (typeof first === "string" && first.length > 0) return first;
    } catch (_) { /* fall back to legacy */ }
  }
  return Deno.env.get(legacyVar) ?? "";
}

const SECRET_KEY = pickKey("SUPABASE_SECRET_KEYS", "SUPABASE_SERVICE_ROLE_KEY");
const PUBLISHABLE_KEY = pickKey("SUPABASE_PUBLISHABLE_KEYS", "SUPABASE_ANON_KEY");

const MAX_BODY_BYTES = 8192;
const MAX_EMAIL_BYTES = 254;
const MIN_PASSWORD = 8;
const MAX_PASSWORD_BYTES = 1024;

const MSG = {
  accepted: "لو البيانات صح، بعتنالك رسالة تأكيد على الإيميل. افتح الرسالة وأكّد الإيميل عشان تقدر تسجل الدخول.",
  invite: "كود الدعوة غير صالح أو مستخدم من قبل. اطلب كود جديد من مسؤول التطبيق",
  email: "راجع الإيميل",
  password: "كلمة المرور لازم ٨ حروف على الأقل",
  request: "راجع البيانات",
  rate: "حاول تاني بعد شوية",
  busy: "التسجيل مش متاح دلوقتي، جرب تاني بعد شوية",
};

function json(status: number, body: Record<string, unknown>, extra: Record<string, string> = {}) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store", ...extra },
  });
}

const EMAIL_RE = /^[^@\s]+@[^@\s]+\.[^@\s]+$/;

async function readJson(request: Request): Promise<Record<string, unknown>> {
  const declared = Number(request.headers.get("content-length"));
  if (Number.isFinite(declared) && declared > MAX_BODY_BYTES) throw new Error("too_large");
  const text = await request.text();
  if (text.length > MAX_BODY_BYTES) throw new Error("too_large");
  let parsed: unknown;
  try { parsed = JSON.parse(text); } catch { throw new Error("bad_json"); }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) throw new Error("bad_json");
  return parsed as Record<string, unknown>;
}

function str(v: unknown, max: number): string {
  return typeof v === "string" && v.length <= max ? v : "";
}

function log(event: string, fields: Record<string, unknown> = {}) {
  try { console.error(JSON.stringify({ event, ...fields, at: new Date().toISOString() })); } catch (_) { /* ignore */ }
}

async function precheck(email: string, code: string, claim: string): Promise<string | null> {
  const res = await fetch(`${SUPABASE_URL}/rest/v1/rpc/martiq_signup_precheck`, {
    method: "POST",
    headers: { apikey: SECRET_KEY, authorization: `Bearer ${SECRET_KEY}`, "content-type": "application/json" },
    body: JSON.stringify({ p_email: email, p_code: code || null, p_claim: claim || null }),
    signal: AbortSignal.timeout(5000),
    redirect: "error",
  });
  if (!res.ok) throw new Error(`precheck_${res.status}`);
  const verdict = await res.json();
  return typeof verdict === "string" && verdict.length > 0 ? verdict : null;
}

Deno.serve(async (request) => {
  if (request.method !== "POST") return json(405, { ok: false, code: "method_not_allowed", message: MSG.request });

  let body: Record<string, unknown>;
  try { body = await readJson(request); } catch { return json(400, { ok: false, code: "invalid_request", message: MSG.request }); }

  const email = str(body.email, MAX_EMAIL_BYTES).trim().toLowerCase();
  const password = typeof body.password === "string" ? body.password : "";
  const data = (body.data && typeof body.data === "object" && !Array.isArray(body.data)) ? body.data as Record<string, unknown> : {};
  const code = str(body.invite_code, 64) || str(data.invite_code, 64);
  const claim = str(body.invite_claim, 64) || str(data.invite_claim, 64);

  if (!email || !EMAIL_RE.test(email)) return json(400, { ok: false, code: "invalid_email", message: MSG.email });
  if (password.length < MIN_PASSWORD) return json(400, { ok: false, code: "password_too_short", message: MSG.password });
  if (password.length > MAX_PASSWORD_BYTES) return json(400, { ok: false, code: "invalid_request", message: MSG.request });

  // 0) Counter first, before anything can reject the request: invite_gate's counter
  // rolls back with the rejected insert, so a wrong guess would otherwise leave no rate
  // row at all, and the precheck below already rejects bad codes before we get here.
  // This call commits on its own; the admin create further down is a separate transaction.
  if (code) {
    try {
      const gate = await fetch(`${SUPABASE_URL}/rest/v1/rpc/martiq_invite_admit_code`, {
        method: "POST",
        // Secret key on purpose: this RPC is granted to service_role only, so an
        // unauthenticated caller cannot hit it directly to burn a code's or an email's
        // counter. A publishable-key call answers 403 here and the counter never runs.
        headers: { apikey: SECRET_KEY, authorization: `Bearer ${SECRET_KEY}`, "content-type": "application/json" },
        // scope + code + email: the per-code counter alone lets an attacker cycle codes,
        // so the same call also counts the email key.
        body: JSON.stringify({ p_scope: "signup", p_code: code, p_email: email }),
        signal: AbortSignal.timeout(5000),
        redirect: "error",
      });
      if (gate.ok) {
        // The function answers a bare boolean: false means the counter refused this attempt.
        const admitted = await gate.json().catch(() => null);
        if (admitted === false) {
          log("counter_rejected", { email });
          return json(400, { ok: false, code: "invite_invalid", message: MSG.invite });
        }
      } else {
        log("counter_not_ok", { status: gate.status });
      }
    } catch (e) {
      // Never block a legitimate signup on the counter call; the gate still runs on insert.
      log("counter_failed", { err: String(e) });
    }
  }

  // 1) Invite state first - before anything touches account existence.
  let verdict: string | null;
  try { verdict = await precheck(email, code, claim); }
  catch (e) { log("precheck_failed", { err: String(e) }); return json(503, { ok: false, code: "temporarily_unavailable", message: MSG.busy }, { "retry-after": "5" }); }

  if (verdict === "invalid_email") return json(400, { ok: false, code: "invalid_email", message: MSG.email });
  if (verdict === "invite_required" || verdict === "invite_invalid") return json(400, { ok: false, code: "invite_invalid", message: MSG.invite });
  if (verdict !== null) return json(400, { ok: false, code: "invalid_request", message: MSG.request });

  const metadata: Record<string, unknown> = {};
  for (const k of ["username", "shop_name", "invite_code", "invite_claim"]) {
    const v = body[k] ?? data[k];
    if (typeof v === "string" && v.length <= 200) metadata[k] = v;
  }

  // 2) Create through the admin API (works with "disable signup"; invite_gate still applies).
  try {
    const created = await fetch(`${SUPABASE_URL}/auth/v1/admin/users`, {
      method: "POST",
      headers: { apikey: SECRET_KEY, authorization: `Bearer ${SECRET_KEY}`, "content-type": "application/json" },
      body: JSON.stringify({ email, password, email_confirm: false, user_metadata: metadata }),
      signal: AbortSignal.timeout(8000),
      redirect: "error",
    });
    if (!created.ok) {
      const detail = await created.text();
      log("admin_create_not_ok", { status: created.status, detail: detail.slice(0, 200) });
    }
  } catch (e) {
    log("admin_create_failed", { err: String(e) });
    return json(503, { ok: false, code: "temporarily_unavailable", message: MSG.busy }, { "retry-after": "5" });
  }

  // 3) Confirmation email. /resend answers 200 for every address, existing or not.
  try {
    const resend = await fetch(`${SUPABASE_URL}/auth/v1/resend`, {
      method: "POST",
      headers: { apikey: PUBLISHABLE_KEY, "content-type": "application/json" },
      body: JSON.stringify({ type: "signup", email }),
      signal: AbortSignal.timeout(8000),
      redirect: "error",
    });
    if (resend.status === 429) return json(429, { ok: false, code: "rate_limited", message: MSG.rate }, { "retry-after": "60" });
  } catch (e) {
    log("resend_failed", { err: String(e) });
  }

  // 4) One answer for created / already registered / anything else.
  return json(200, { ok: true, code: "accepted", message: MSG.accepted });
});
