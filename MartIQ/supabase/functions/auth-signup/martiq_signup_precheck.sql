create or replace function public.martiq_signup_precheck(p_email text, p_code text default null, p_claim text default null)
returns text
language plpgsql
security definer
set search_path to 'public', 'auth'
as $fn$
declare
  mail text := lower(trim(coalesce(p_email, '')));
  tok text := nullif(trim(coalesce(p_claim, '')), '');
  cod text := nullif(public.invite_norm(coalesce(p_code, '')), '');
  remail text;
  rid uuid;
  ruser uuid;
  live boolean;
begin
  if mail = '' or mail !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    return 'invalid_email';
  end if;

  if not public.invite_required(mail) then
    return null;
  end if;

  if tok is not null and tok ~* '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' then
    select r.email into remail
      from public.invite_redemptions r
      join public.invite_codes c on c.id = r.code_id
     where r.claim_token = tok::uuid
       and r.user_id is null
       and not c.revoked
       and (c.expires_at is null or c.expires_at > now());
    if found then
      if remail is null or lower(trim(remail)) = mail then
        return null;
      end if;
      return 'invite_invalid';
    end if;
  end if;

  if cod is not null then
    select r.id, r.user_id, (not c.revoked and (c.expires_at is null or c.expires_at > now()))
      into rid, ruser, live
      from public.invite_redemptions r
      join public.invite_codes c on c.id = r.code_id
     where c.code = cod
       and lower(coalesce(r.email, '')) = mail
     order by r.redeemed_at desc
     limit 1;

    if rid is not null then
      if not live then
        return 'invite_invalid';
      end if;
      if ruser is not null then
        if exists (select 1 from auth.users u where u.id = ruser) then
          return null;
        end if;
        return 'invite_invalid';
      end if;
      return null;
    end if;

    if exists (select 1
                 from public.invite_codes c
                where c.code = cod
                  and not c.revoked
                  and (c.expires_at is null or c.expires_at > now())
                  and (c.max_uses is null or c.uses < c.max_uses)) then
      return null;
    end if;

    return 'invite_invalid';
  end if;

  if exists (select 1
               from public.invite_redemptions r
               join public.invite_codes c on c.id = r.code_id
              where r.user_id is null
                and lower(coalesce(r.email, '')) = mail
                and not c.revoked
                and (c.expires_at is null or c.expires_at > now())) then
    return null;
  end if;

  return 'invite_required';
end
$fn$;
