-- MartIQ schema snapshot (structure only, no data)
-- project: ivjhfwuczxpcehmlxjle  region: eu-west-1  postgres: 17
-- captured: 2026-12-19 (Africa/Cairo) from the live project via the Management API
-- what is here: extensions, enum types, sequences, tables, constraints, indexes,
--   RLS enablement, policies (public + storage), functions with their search_path
--   and security mode, function ACLs, triggers, table grants, pg_cron jobs, views.
-- what is NOT here: table data, auth users, storage objects, edge function source
--   (that lives in the repo under supabase/functions), project settings.

-- ===== EXTENSIONS (6) =====
CREATE EXTENSION IF NOT EXISTS pg_cron WITH SCHEMA pg_catalog;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS pg_stat_statements WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS supabase_vault WITH SCHEMA vault;
CREATE EXTENSION IF NOT EXISTS pg_net WITH SCHEMA public;
-- ENUM TYPES: (none)

-- ===== SEQUENCES (3) =====
CREATE SEQUENCE IF NOT EXISTS public.invite_claim_attempts_id_seq AS bigint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807;
CREATE SEQUENCE IF NOT EXISTS public.audit_log_id_seq AS bigint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807;
CREATE SEQUENCE IF NOT EXISTS public.archive_batches_id_seq AS bigint START WITH 1 INCREMENT BY 1 MINVALUE 1 MAXVALUE 9223372036854775807;

-- ===== TABLES (24) =====
CREATE TABLE IF NOT EXISTS public.admin_users (
  user_id uuid NOT NULL,
  granted_at timestamp with time zone DEFAULT now() NOT NULL,
  granted_by uuid,
  note text
);
CREATE TABLE IF NOT EXISTS public.archive_batches (
  id bigint GENERATED ALWAYS AS IDENTITY NOT NULL,
  user_id uuid NOT NULL,
  period text NOT NULL,
  cutoff timestamp with time zone NOT NULL,
  rows_by_table jsonb NOT NULL,
  rows_total integer NOT NULL,
  bytes integer NOT NULL,
  sha256 text NOT NULL,
  storage_path text NOT NULL,
  drive_file_id text,
  verified_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted_at timestamp with time zone,
  run_id uuid,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  drive_sha256 text
);
CREATE TABLE IF NOT EXISTS public.archive_runs (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  started_at timestamp with time zone DEFAULT now() NOT NULL,
  finished_at timestamp with time zone,
  mode text DEFAULT 'real'::text NOT NULL,
  cutoff timestamp with time zone NOT NULL,
  users integer DEFAULT 0 NOT NULL,
  batches integer DEFAULT 0 NOT NULL,
  rows_deleted integer DEFAULT 0 NOT NULL,
  result jsonb,
  error text
);
CREATE TABLE IF NOT EXISTS public.audit_log (
  id bigint DEFAULT nextval('audit_log_id_seq'::regclass) NOT NULL,
  at timestamp with time zone DEFAULT now() NOT NULL,
  table_name text NOT NULL,
  op text NOT NULL,
  row_id text,
  actor uuid,
  old_row jsonb,
  new_row jsonb,
  target_user uuid,
  details jsonb
);
CREATE TABLE IF NOT EXISTS public.customers (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid() NOT NULL,
  name text NOT NULL,
  amount numeric DEFAULT 0 NOT NULL,
  due_date date,
  note text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted boolean DEFAULT false NOT NULL,
  paid boolean DEFAULT false NOT NULL
);
CREATE TABLE IF NOT EXISTS public.deleted_accounts (
  user_id uuid NOT NULL,
  email text,
  deleted_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted_by uuid
);
CREATE TABLE IF NOT EXISTS public.expenses (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid() NOT NULL,
  local_id bigint,
  title text NOT NULL,
  amount numeric NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted boolean DEFAULT false NOT NULL,
  due_date date,
  paid boolean DEFAULT false NOT NULL
);
CREATE TABLE IF NOT EXISTS public.invite_claim_attempts (
  id bigint DEFAULT nextval('invite_claim_attempts_id_seq'::regclass) NOT NULL,
  user_id uuid NOT NULL,
  at timestamp with time zone DEFAULT now() NOT NULL,
  ok boolean DEFAULT false NOT NULL
);
CREATE TABLE IF NOT EXISTS public.invite_codes (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  code text NOT NULL,
  created_by uuid DEFAULT auth.uid() NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  max_uses integer DEFAULT 1,
  uses integer DEFAULT 0 NOT NULL,
  expires_at timestamp with time zone,
  revoked boolean DEFAULT false NOT NULL,
  note text,
  batch_id uuid
);
CREATE TABLE IF NOT EXISTS public.invite_exempt_emails (
  email text NOT NULL,
  note text,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);
CREATE TABLE IF NOT EXISTS public.invite_redemptions (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  code_id uuid NOT NULL,
  user_id uuid,
  email text,
  redeemed_at timestamp with time zone DEFAULT now() NOT NULL,
  claim_token uuid DEFAULT gen_random_uuid() NOT NULL,
  signup_email text,
  superseded_at timestamp with time zone
);
CREATE TABLE IF NOT EXISTS public.login_attempts (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  created_at timestamp with time zone DEFAULT clock_timestamp() NOT NULL,
  email_key text NOT NULL
);
CREATE TABLE IF NOT EXISTS public.login_ip_attempts (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  ip_key text NOT NULL,
  created_at timestamp with time zone DEFAULT clock_timestamp() NOT NULL
);
CREATE TABLE IF NOT EXISTS public.login_ip_throttle (
  ip_key text NOT NULL,
  fails integer DEFAULT 0 NOT NULL,
  window_started_at timestamp with time zone DEFAULT now() NOT NULL,
  blocked_until timestamp with time zone,
  updated_at timestamp with time zone DEFAULT now() NOT NULL
);
CREATE TABLE IF NOT EXISTS public.login_throttle (
  email text NOT NULL,
  fails integer DEFAULT 0 NOT NULL,
  first_fail_at timestamp with time zone DEFAULT now() NOT NULL,
  locked_until timestamp with time zone,
  lock_level integer DEFAULT 0 NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL
);
CREATE TABLE IF NOT EXISTS public.notifications (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  sender_id uuid,
  user_id uuid,
  title text NOT NULL,
  body text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL
);
CREATE TABLE IF NOT EXISTS public.products (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid() NOT NULL,
  shop_id uuid,
  code text NOT NULL,
  name text NOT NULL,
  quantity numeric DEFAULT 0 NOT NULL,
  avg_cost numeric DEFAULT 0 NOT NULL,
  sale_price numeric DEFAULT 0 NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted boolean DEFAULT false NOT NULL,
  created_by uuid DEFAULT auth.uid(),
  updated_by uuid DEFAULT auth.uid(),
  stock_claimed_at timestamp with time zone
);
CREATE TABLE IF NOT EXISTS public.profiles (
  user_id uuid NOT NULL,
  username text NOT NULL,
  shop_name text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  is_admin boolean DEFAULT false NOT NULL,
  is_frozen boolean DEFAULT false NOT NULL,
  is_deleted boolean DEFAULT false NOT NULL,
  show_shop_name boolean DEFAULT false NOT NULL,
  stock_model text DEFAULT 'client'::text NOT NULL,
  stock_epoch timestamp with time zone
);
CREATE TABLE IF NOT EXISTS public.returns (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid(),
  code text,
  product_name text,
  kind text,
  qty numeric,
  unit_price numeric,
  unit_cost numeric,
  amount numeric,
  profit_delta numeric DEFAULT 0,
  reason text,
  created_at timestamp with time zone DEFAULT now(),
  updated_at timestamp with time zone DEFAULT now(),
  deleted boolean DEFAULT false,
  stock_applied boolean DEFAULT true NOT NULL
);
CREATE TABLE IF NOT EXISTS public.sales (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid() NOT NULL,
  local_id bigint,
  code text NOT NULL,
  product_name text NOT NULL,
  qty numeric NOT NULL,
  unit_price numeric NOT NULL,
  unit_cost numeric NOT NULL,
  revenue numeric NOT NULL,
  gross_profit numeric NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted boolean DEFAULT false NOT NULL,
  order_no text,
  device_id text DEFAULT ''::text NOT NULL
);
CREATE TABLE IF NOT EXISTS public.shops (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid() NOT NULL,
  name text NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted boolean DEFAULT false NOT NULL
);
CREATE TABLE IF NOT EXISTS public.source_products (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid() NOT NULL,
  source_code text NOT NULL,
  product_name text NOT NULL,
  local_id bigint,
  deleted boolean DEFAULT false NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL
);
CREATE TABLE IF NOT EXISTS public.stock_moves (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid() NOT NULL,
  local_id bigint,
  code text NOT NULL,
  qty numeric NOT NULL,
  unit_cost numeric NOT NULL,
  total_cost numeric NOT NULL,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted boolean DEFAULT false NOT NULL,
  kind text,
  device_id text DEFAULT ''::text NOT NULL,
  target_qty numeric
);
CREATE TABLE IF NOT EXISTS public.suppliers (
  id uuid DEFAULT gen_random_uuid() NOT NULL,
  user_id uuid DEFAULT auth.uid() NOT NULL,
  name text NOT NULL,
  amount numeric DEFAULT 0 NOT NULL,
  due_date date,
  note text,
  created_at timestamp with time zone DEFAULT now() NOT NULL,
  updated_at timestamp with time zone DEFAULT now() NOT NULL,
  deleted boolean DEFAULT false NOT NULL,
  paid boolean DEFAULT false NOT NULL
);

-- ===== CONSTRAINTS (87) =====
ALTER TABLE public.admin_users ADD CONSTRAINT admin_users_pkey PRIMARY KEY (user_id);
ALTER TABLE public.admin_users ADD CONSTRAINT admin_users_user_id_fkey FOREIGN KEY (user_id) REFERENCES profiles(user_id) ON DELETE CASCADE;
ALTER TABLE public.archive_batches ADD CONSTRAINT archive_batches_pkey PRIMARY KEY (id);
ALTER TABLE public.archive_batches ADD CONSTRAINT archive_batches_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.archive_batches ADD CONSTRAINT archive_batches_user_id_period_key UNIQUE (user_id, period);
ALTER TABLE public.archive_runs ADD CONSTRAINT archive_runs_pkey PRIMARY KEY (id);
ALTER TABLE public.audit_log ADD CONSTRAINT audit_log_pkey PRIMARY KEY (id);
ALTER TABLE public.customers ADD CONSTRAINT customers_amount_cap CHECK ((amount <= '1000000000000'::numeric));
ALTER TABLE public.customers ADD CONSTRAINT customers_name_len CHECK ((length(name) <= 200));
ALTER TABLE public.customers ADD CONSTRAINT customers_note_len CHECK ((length(COALESCE(note, ''::text)) <= 2000));
ALTER TABLE public.customers ADD CONSTRAINT customers_pkey PRIMARY KEY (id);
ALTER TABLE public.customers ADD CONSTRAINT customers_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.deleted_accounts ADD CONSTRAINT deleted_accounts_pkey PRIMARY KEY (user_id);
ALTER TABLE public.expenses ADD CONSTRAINT expenses_amount_cap CHECK ((amount <= '1000000000000'::numeric));
ALTER TABLE public.expenses ADD CONSTRAINT expenses_amount_nonneg CHECK ((amount >= (0)::numeric));
ALTER TABLE public.expenses ADD CONSTRAINT expenses_pkey PRIMARY KEY (id);
ALTER TABLE public.expenses ADD CONSTRAINT expenses_title_len CHECK ((length(title) <= 200));
ALTER TABLE public.expenses ADD CONSTRAINT expenses_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.invite_claim_attempts ADD CONSTRAINT invite_claim_attempts_pkey PRIMARY KEY (id);
ALTER TABLE public.invite_codes ADD CONSTRAINT invite_codes_code_format CHECK (((code ~ '^[A-HJ-NP-Z2-9]{8}$'::text) OR (code ~ '^[A-HJ-NP-Z2-9]{12}$'::text)));
ALTER TABLE public.invite_codes ADD CONSTRAINT invite_codes_code_key UNIQUE (code);
ALTER TABLE public.invite_codes ADD CONSTRAINT invite_codes_max_uses_range CHECK (((max_uses IS NULL) OR (max_uses >= 1)));
ALTER TABLE public.invite_codes ADD CONSTRAINT invite_codes_pkey PRIMARY KEY (id);
ALTER TABLE public.invite_codes ADD CONSTRAINT invite_codes_uses_nonneg CHECK ((uses >= 0));
ALTER TABLE public.invite_exempt_emails ADD CONSTRAINT invite_exempt_emails_pkey PRIMARY KEY (email);
ALTER TABLE public.invite_redemptions ADD CONSTRAINT invite_redemptions_claim_token_key UNIQUE (claim_token);
ALTER TABLE public.invite_redemptions ADD CONSTRAINT invite_redemptions_code_id_fkey FOREIGN KEY (code_id) REFERENCES invite_codes(id) ON DELETE CASCADE;
ALTER TABLE public.invite_redemptions ADD CONSTRAINT invite_redemptions_pkey PRIMARY KEY (id);
ALTER TABLE public.login_attempts ADD CONSTRAINT login_attempts_pkey PRIMARY KEY (id);
ALTER TABLE public.login_ip_attempts ADD CONSTRAINT login_ip_attempts_pkey PRIMARY KEY (id);
ALTER TABLE public.login_ip_throttle ADD CONSTRAINT login_ip_throttle_pkey PRIMARY KEY (ip_key);
ALTER TABLE public.login_throttle ADD CONSTRAINT login_throttle_pkey PRIMARY KEY (email);
ALTER TABLE public.notifications ADD CONSTRAINT notifications_body_len CHECK ((length(COALESCE(body, ''::text)) <= 2000));
ALTER TABLE public.notifications ADD CONSTRAINT notifications_pkey PRIMARY KEY (id);
ALTER TABLE public.notifications ADD CONSTRAINT notifications_title_len CHECK ((length(title) <= 200));
ALTER TABLE public.products ADD CONSTRAINT products_avg_cost_nonneg CHECK ((avg_cost >= (0)::numeric));
ALTER TABLE public.products ADD CONSTRAINT products_code_len CHECK ((length(code) <= 200));
ALTER TABLE public.products ADD CONSTRAINT products_name_len CHECK ((length(name) <= 200));
ALTER TABLE public.products ADD CONSTRAINT products_pkey PRIMARY KEY (id);
ALTER TABLE public.products ADD CONSTRAINT products_quantity_nonneg CHECK ((quantity >= (0)::numeric));
ALTER TABLE public.products ADD CONSTRAINT products_sale_price_nonneg CHECK ((sale_price >= (0)::numeric));
ALTER TABLE public.products ADD CONSTRAINT products_shop_id_fkey FOREIGN KEY (shop_id) REFERENCES shops(id) ON DELETE SET NULL;
ALTER TABLE public.products ADD CONSTRAINT products_user_id_code_key UNIQUE (user_id, code);
ALTER TABLE public.products ADD CONSTRAINT products_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.products ADD CONSTRAINT products_value_cap CHECK (((quantity <= '1000000000000'::numeric) AND (sale_price <= '1000000000000'::numeric) AND (avg_cost <= '1000000000000'::numeric)));
ALTER TABLE public.profiles ADD CONSTRAINT profiles_pkey PRIMARY KEY (user_id);
ALTER TABLE public.profiles ADD CONSTRAINT profiles_shop_name_len CHECK ((length(COALESCE(shop_name, ''::text)) <= 200));
ALTER TABLE public.profiles ADD CONSTRAINT profiles_stock_model_check CHECK ((stock_model = ANY (ARRAY['client'::text, 'server'::text]))) NOT VALID;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_username_len CHECK ((length(COALESCE(username, ''::text)) <= 200));
ALTER TABLE public.returns ADD CONSTRAINT returns_amount_nonneg CHECK ((amount >= (0)::numeric));
ALTER TABLE public.returns ADD CONSTRAINT returns_pkey PRIMARY KEY (id);
ALTER TABLE public.returns ADD CONSTRAINT returns_product_name_len CHECK ((length(COALESCE(product_name, ''::text)) <= 200));
ALTER TABLE public.returns ADD CONSTRAINT returns_qty_positive CHECK ((qty > (0)::numeric));
ALTER TABLE public.returns ADD CONSTRAINT returns_reason_len CHECK ((length(COALESCE(reason, ''::text)) <= 2000));
ALTER TABLE public.returns ADD CONSTRAINT returns_unit_cost_nonneg CHECK ((unit_cost >= (0)::numeric));
ALTER TABLE public.returns ADD CONSTRAINT returns_unit_price_nonneg CHECK ((unit_price >= (0)::numeric));
ALTER TABLE public.returns ADD CONSTRAINT returns_value_cap CHECK (((qty <= '1000000000000'::numeric) AND (unit_price <= '1000000000000'::numeric) AND (unit_cost <= '1000000000000'::numeric) AND (amount <= '1000000000000'::numeric) AND (COALESCE(profit_delta, (0)::numeric) <= '1000000000000'::numeric)));
ALTER TABLE public.sales ADD CONSTRAINT sales_code_len CHECK ((length(code) <= 200));
ALTER TABLE public.sales ADD CONSTRAINT sales_pkey PRIMARY KEY (id);
ALTER TABLE public.sales ADD CONSTRAINT sales_product_name_len CHECK ((length(product_name) <= 200));
ALTER TABLE public.sales ADD CONSTRAINT sales_qty_positive CHECK ((qty > (0)::numeric));
ALTER TABLE public.sales ADD CONSTRAINT sales_revenue_nonneg CHECK ((revenue >= (0)::numeric));
ALTER TABLE public.sales ADD CONSTRAINT sales_unit_cost_nonneg CHECK ((unit_cost >= (0)::numeric));
ALTER TABLE public.sales ADD CONSTRAINT sales_unit_price_nonneg CHECK ((unit_price >= (0)::numeric));
ALTER TABLE public.sales ADD CONSTRAINT sales_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.sales ADD CONSTRAINT sales_value_cap CHECK (((qty <= '1000000000000'::numeric) AND (unit_price <= '1000000000000'::numeric) AND (unit_cost <= '1000000000000'::numeric) AND (revenue <= '1000000000000'::numeric) AND (COALESCE(gross_profit, (0)::numeric) <= '1000000000000'::numeric) AND (COALESCE(gross_profit, (0)::numeric) >= '-1000000000000'::numeric)));
ALTER TABLE public.shops ADD CONSTRAINT shops_name_len CHECK ((length(name) <= 200));
ALTER TABLE public.shops ADD CONSTRAINT shops_pkey PRIMARY KEY (id);
ALTER TABLE public.shops ADD CONSTRAINT shops_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.source_products ADD CONSTRAINT source_products_pkey PRIMARY KEY (id);
ALTER TABLE public.source_products ADD CONSTRAINT source_products_product_name_len CHECK ((length(product_name) <= 200));
ALTER TABLE public.source_products ADD CONSTRAINT source_products_source_code_len CHECK ((length(source_code) <= 200));
ALTER TABLE public.source_products ADD CONSTRAINT source_products_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.source_products ADD CONSTRAINT source_products_user_source_key UNIQUE (user_id, source_code);
ALTER TABLE public.stock_moves ADD CONSTRAINT stock_moves_kind_check CHECK (((kind IS NULL) OR (kind = ANY (ARRAY['purchase'::text, 'return_sale'::text, 'return_purchase'::text, 'adjust'::text])))) NOT VALID;
ALTER TABLE public.stock_moves ADD CONSTRAINT stock_moves_pkey PRIMARY KEY (id);
ALTER TABLE public.stock_moves ADD CONSTRAINT stock_moves_purchase_qty_positive CHECK (((kind IS DISTINCT FROM 'purchase'::text) OR (qty >= (0)::numeric))) NOT VALID;
ALTER TABLE public.stock_moves ADD CONSTRAINT stock_moves_total_cost_invariant CHECK ((abs((total_cost - (qty * unit_cost))) <= 0.01));
ALTER TABLE public.stock_moves ADD CONSTRAINT stock_moves_unit_cost_nonneg CHECK ((unit_cost >= (0)::numeric));
ALTER TABLE public.stock_moves ADD CONSTRAINT stock_moves_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;
ALTER TABLE public.stock_moves ADD CONSTRAINT stock_moves_value_cap CHECK (((qty <= '1000000000000'::numeric) AND (unit_cost <= '1000000000000'::numeric) AND (total_cost <= '1000000000000'::numeric)));
ALTER TABLE public.suppliers ADD CONSTRAINT suppliers_amount_cap CHECK ((amount <= '1000000000000'::numeric));
ALTER TABLE public.suppliers ADD CONSTRAINT suppliers_name_len CHECK ((length(name) <= 200));
ALTER TABLE public.suppliers ADD CONSTRAINT suppliers_note_len CHECK ((length(COALESCE(note, ''::text)) <= 2000));
ALTER TABLE public.suppliers ADD CONSTRAINT suppliers_pkey PRIMARY KEY (id);
ALTER TABLE public.suppliers ADD CONSTRAINT suppliers_user_id_fkey FOREIGN KEY (user_id) REFERENCES auth.users(id) ON DELETE CASCADE;

-- ===== INDEXES (22) =====
CREATE INDEX audit_log_action_idx ON public.audit_log USING btree (op, at DESC) WHERE (table_name = 'admin_actions'::text);
CREATE INDEX audit_log_at_idx ON public.audit_log USING btree (at DESC);
CREATE INDEX audit_log_tbl_at_idx ON public.audit_log USING btree (table_name, at DESC);
CREATE INDEX customers_user_updated_idx ON public.customers USING btree (user_id, updated_at);
CREATE INDEX expenses_user_updated_idx ON public.expenses USING btree (user_id, updated_at);
CREATE INDEX idx_sales_user_code_created ON public.sales USING btree (user_id, code, created_at);
CREATE INDEX invite_claim_attempts_user_idx ON public.invite_claim_attempts USING btree (user_id, at DESC);
CREATE INDEX invite_codes_batch_idx ON public.invite_codes USING btree (batch_id);
CREATE INDEX invite_redemptions_code_idx ON public.invite_redemptions USING btree (code_id);
CREATE INDEX martiq_login_attempts_key_time ON public.login_attempts USING btree (email_key, created_at DESC);
CREATE INDEX martiq_login_ip_attempts_key_time ON public.login_ip_attempts USING btree (ip_key, created_at DESC);
CREATE INDEX notifications_created_idx ON public.notifications USING btree (created_at DESC);
CREATE INDEX products_user_updated_idx ON public.products USING btree (user_id, updated_at);
CREATE INDEX returns_user_updated_idx ON public.returns USING btree (user_id, updated_at);
CREATE INDEX sales_user_updated_idx ON public.sales USING btree (user_id, updated_at);
CREATE INDEX shops_user_updated_idx ON public.shops USING btree (user_id, updated_at);
CREATE INDEX stock_moves_user_updated_idx ON public.stock_moves USING btree (user_id, updated_at);
CREATE INDEX suppliers_user_updated_idx ON public.suppliers USING btree (user_id, updated_at);
CREATE UNIQUE INDEX invite_redemptions_one_active_per_user ON public.invite_redemptions USING btree (user_id) WHERE ((user_id IS NOT NULL) AND (superseded_at IS NULL));
CREATE UNIQUE INDEX sales_user_device_local_uidx ON public.sales USING btree (user_id, device_id, local_id);
CREATE UNIQUE INDEX sales_user_order_uidx ON public.sales USING btree (user_id, order_no);
CREATE UNIQUE INDEX stock_moves_user_device_local_uidx ON public.stock_moves USING btree (user_id, device_id, local_id);

-- ===== ROW LEVEL SECURITY (24) =====
ALTER TABLE public.admin_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.archive_batches ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.archive_runs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.audit_log ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.deleted_accounts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.expenses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invite_claim_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invite_codes ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invite_exempt_emails ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.invite_redemptions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.login_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.login_ip_attempts ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.login_ip_throttle ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.login_throttle ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.returns ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.shops ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.source_products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stock_moves ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.suppliers ENABLE ROW LEVEL SECURITY;
-- RLS FORCE: (none)

-- ===== POLICIES (61) =====
CREATE POLICY audit_log_admin_read ON public.audit_log AS PERMISSIVE FOR SELECT TO authenticated USING (is_admin());
CREATE POLICY session_gate ON public.audit_log AS RESTRICTIVE FOR SELECT TO authenticated USING (session_is_current());
CREATE POLICY access_gate ON public.customers AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY customers_frozen_guard ON public.customers AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY customers_frozen_no_delete ON public.customers AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY customers_own_rows ON public.customers AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY session_gate ON public.customers AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY deleted_accounts_admin_read ON public.deleted_accounts AS PERMISSIVE FOR SELECT TO authenticated USING (is_admin());
CREATE POLICY session_gate ON public.deleted_accounts AS RESTRICTIVE FOR SELECT TO authenticated USING (session_is_current());
CREATE POLICY access_gate ON public.expenses AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY expenses_frozen_guard ON public.expenses AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY expenses_frozen_no_delete ON public.expenses AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY own_rows ON public.expenses AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY session_gate ON public.expenses AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY access_gate ON public.notifications AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY notifications_admin_delete ON public.notifications AS PERMISSIVE FOR DELETE TO authenticated USING ((is_admin() AND (NOT is_frozen())));
CREATE POLICY notifications_admin_insert ON public.notifications AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK ((is_admin() AND (NOT is_frozen())));
CREATE POLICY notifications_visible_rows ON public.notifications AS PERMISSIVE FOR SELECT TO authenticated USING (((user_id IS NULL) OR (user_id = auth.uid()) OR is_admin()));
CREATE POLICY session_gate ON public.notifications AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY access_gate ON public.products AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY own_rows ON public.products AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY products_frozen_guard ON public.products AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY products_frozen_no_delete ON public.products AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY session_gate ON public.products AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY access_gate ON public.profiles AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY profiles_admin_read ON public.profiles AS PERMISSIVE FOR SELECT TO authenticated USING (is_admin());
CREATE POLICY profiles_self_insert ON public.profiles AS PERMISSIVE FOR INSERT TO authenticated WITH CHECK (((auth.uid() = user_id) AND (NOT is_frozen())));
CREATE POLICY profiles_self_read ON public.profiles AS PERMISSIVE FOR SELECT TO authenticated USING ((auth.uid() = user_id));
CREATE POLICY profiles_self_update ON public.profiles AS PERMISSIVE FOR UPDATE TO authenticated USING ((auth.uid() = user_id)) WITH CHECK (((auth.uid() = user_id) AND (NOT is_frozen())));
CREATE POLICY session_gate ON public.profiles AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY access_gate ON public.returns AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY returns_frozen_guard ON public.returns AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY returns_frozen_no_delete ON public.returns AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY returns_own_rows ON public.returns AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY session_gate ON public.returns AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY access_gate ON public.sales AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY own_rows ON public.sales AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY sales_frozen_guard ON public.sales AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY sales_frozen_no_delete ON public.sales AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY session_gate ON public.sales AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY access_gate ON public.shops AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY own_rows ON public.shops AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY session_gate ON public.shops AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY shops_frozen_guard ON public.shops AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY shops_frozen_no_delete ON public.shops AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY access_gate ON public.source_products AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY session_gate ON public.source_products AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY source_products_frozen_guard ON public.source_products AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY source_products_frozen_no_delete ON public.source_products AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY source_products_own_rows ON public.source_products AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY access_gate ON public.stock_moves AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY own_rows ON public.stock_moves AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY session_gate ON public.stock_moves AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY stock_moves_frozen_guard ON public.stock_moves AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY stock_moves_frozen_no_delete ON public.stock_moves AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY access_gate ON public.suppliers AS RESTRICTIVE FOR ALL TO authenticated USING (access_allowed()) WITH CHECK (access_allowed());
CREATE POLICY session_gate ON public.suppliers AS RESTRICTIVE FOR ALL TO authenticated USING (session_is_current()) WITH CHECK (session_is_current());
CREATE POLICY suppliers_frozen_guard ON public.suppliers AS RESTRICTIVE FOR ALL TO authenticated USING (true) WITH CHECK ((NOT is_frozen()));
CREATE POLICY suppliers_frozen_no_delete ON public.suppliers AS RESTRICTIVE FOR DELETE TO authenticated USING ((NOT is_frozen()));
CREATE POLICY suppliers_own_rows ON public.suppliers AS PERMISSIVE FOR ALL TO authenticated USING ((auth.uid() = user_id)) WITH CHECK ((auth.uid() = user_id));
CREATE POLICY archive_owner_read ON storage.objects AS PERMISSIVE FOR SELECT TO authenticated USING (((bucket_id = 'martiq-archive'::text) AND ((storage.foldername(name))[1] = (auth.uid())::text)));

-- ===== FUNCTIONS (71) =====
CREATE OR REPLACE FUNCTION public.access_allowed()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
  select case
    when auth.uid() is null then false
    when not exists (select 1 from auth.users u where u.id = auth.uid()) then false
    when public.is_admin() then true
    when coalesce((select p.is_deleted from public.profiles p where p.user_id = auth.uid()), false) then false
    when not public.invite_required((select u.email from auth.users u where u.id = auth.uid())) then true
    else coalesce((
      select not c.revoked and (c.expires_at is null or c.expires_at > now())
        from public.invite_redemptions r
        join public.invite_codes c on c.id = r.code_id
       where r.user_id = auth.uid() and r.superseded_at is null
       order by r.redeemed_at desc limit 1), false)
  end
$function$;
CREATE OR REPLACE FUNCTION public.admin_account_overview()
 RETURNS TABLE(user_id uuid, username text, shop_name text, created_at timestamp with time zone, is_admin boolean, is_frozen boolean, is_deleted boolean, products_count bigint, sales_total numeric, sales_count bigint, last_activity timestamp with time zone)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
if not public.is_admin() then raise exception 'not allowed'; end if;
return query
select p.user_id, p.username, p.shop_name, p.created_at,
       exists (select 1 from public.admin_users a where a.user_id = p.user_id),
       coalesce(p.is_frozen, false), coalesce(p.is_deleted, false),
(select count(*) from public.products x where x.user_id = p.user_id and coalesce(x.deleted, false) = false),
(select coalesce(sum(s.revenue), 0) from public.sales s where s.user_id = p.user_id and coalesce(s.deleted, false) = false),
(select count(*) from public.sales s where s.user_id = p.user_id and coalesce(s.deleted, false) = false),
greatest(p.created_at,
coalesce((select max(s.created_at) from public.sales s where s.user_id = p.user_id), p.created_at),
coalesce((select max(pr.created_at) from public.products pr where pr.user_id = p.user_id), p.created_at))
from public.profiles p;
end $function$;
CREATE OR REPLACE FUNCTION public.admin_delete_account(target uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare
  t text; mail text; cnt int;
  det jsonb := '{}'::jsonb;
  fails jsonb := '{}'::jsonb;
  actor uuid := auth.uid();
  claims text := coalesce(current_setting('request.jwt.claims', true), '');
  claimsub text := coalesce(current_setting('request.jwt.claim.sub', true), '');
begin
if not public.is_admin() then raise exception 'not allowed'; end if;
if target = actor then raise exception 'cannot delete yourself'; end if;
select coalesce(u.email,'') into mail from auth.users u where u.id = target;
insert into public.deleted_accounts (user_id,email,deleted_by) values (target, coalesce(mail,''), actor)
  on conflict (user_id) do update set email=excluded.email, deleted_by=excluded.deleted_by, deleted_at=now();
perform public.revoke_user_sessions(target);
-- the stock triggers call stock_apply for the row owner and refuse when auth.uid() is not that
-- owner, so an admin deleting someone else's rows hits MQS03; keep the target out of server
-- stock mode and run the deletes in a service context. Both are restored below, always.
update public.profiles set stock_model = 'client' where user_id = target;
perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
perform set_config('request.jwt.claim.sub', '', true);
begin
  foreach t in array array['stock_moves','returns','sales','expenses','products','customers','suppliers','notifications','profiles'] loop
    if to_regclass('public.'||t) is not null then
      begin
        execute format('delete from public.%I where user_id = $1', t) using target;
        get diagnostics cnt = row_count;
        det := det || jsonb_build_object(t, cnt);
      exception when others then
        raise log 'admin_delete_account % : %', t, sqlerrm;
        fails := fails || jsonb_build_object(t, sqlstate || ' ' || sqlerrm);
      end;
    end if;
  end loop;
  begin
    delete from public.invite_redemptions where user_id = target;
    get diagnostics cnt = row_count; det := det || jsonb_build_object('invite_redemptions', cnt);
  exception when others then
    raise log 'admin_delete_account redemptions: %', sqlerrm;
    fails := fails || jsonb_build_object('invite_redemptions', sqlstate || ' ' || sqlerrm);
  end;
  begin
    delete from public.invite_claim_attempts where user_id = target;
    get diagnostics cnt = row_count; det := det || jsonb_build_object('invite_claim_attempts', cnt);
  exception when others then
    raise log 'admin_delete_account claims: %', sqlerrm;
    fails := fails || jsonb_build_object('invite_claim_attempts', sqlstate || ' ' || sqlerrm);
  end;
  if fails <> '{}'::jsonb then
    raise exception 'admin_delete_account % failed: %', target, fails::text using errcode = 'MQS04';
  end if;
  delete from auth.users where id = target;
exception when others then
  perform set_config('request.jwt.claims', claims, true);
  perform set_config('request.jwt.claim.sub', claimsub, true);
  raise;
end;
perform set_config('request.jwt.claims', claims, true);
perform set_config('request.jwt.claim.sub', claimsub, true);
perform public.log_admin_action('ACCOUNT_DELETE', target, coalesce(mail,''), det || jsonb_build_object('email', mail));
return true;
end $function$;
CREATE OR REPLACE FUNCTION public.admin_issue_invite(target uuid)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare c text; cid uuid; mail text; i int := 0; v_exp timestamptz := now() + interval '30 days';
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  select email into mail from auth.users where id = target;
  if mail is null then raise exception 'no such user'; end if;
  loop
    c := public.invite_random_code(); i := i + 1;
    begin
      insert into public.invite_codes(code, created_by, max_uses, expires_at, note)
      values (c, auth.uid(), 1, v_exp, 'reissue');
      exit;
    exception when unique_violation then
      if i >= 5 then raise; end if;
    end;
  end loop;
  select id into cid from public.invite_codes where code = c;
  update public.invite_redemptions set superseded_at = now() where user_id = target and superseded_at is null;
  insert into public.invite_redemptions(code_id, user_id, email, signup_email)
  values (cid, target, lower(mail), lower(mail));
  update public.invite_codes set uses = 1 where id = cid;
  update auth.users set banned_until = null where id = target;
  perform public.log_admin_action('INVITE_REISSUE', target, c, jsonb_build_object('code', c, 'expires_at', v_exp));
  return c;
end $function$;
CREATE OR REPLACE FUNCTION public.admin_set_frozen(target uuid, frozen boolean)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare n int := 0;
begin
if not public.is_admin() then raise exception 'not allowed'; end if;
if target = auth.uid() then raise exception 'cannot freeze yourself'; end if;
update public.profiles set is_frozen = frozen where user_id = target;
if frozen then n := public.revoke_user_sessions(target); end if;
perform public.log_admin_action(case when frozen then 'ACCOUNT_FREEZE' else 'ACCOUNT_UNFREEZE' end, target, target::text,
  jsonb_build_object('frozen', frozen, 'sessions_revoked', n));
return true;
end $function$;
CREATE OR REPLACE FUNCTION public.admin_users_audit()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_user uuid;
  v_new  jsonb;
  v_old  jsonb;
  v_cols jsonb;
  v_n    int;
begin
  if tg_op = 'DELETE' then
    v_user := old.user_id;
    v_new  := to_jsonb(old);
  elsif tg_op = 'UPDATE' then
    v_user := new.user_id;
    v_new  := to_jsonb(new);
    v_old  := to_jsonb(old);
  else
    v_user := new.user_id;
    v_new  := to_jsonb(new);
  end if;

  if tg_op = 'UPDATE' then
    select coalesce(jsonb_agg(k order by k), '[]'::jsonb), count(*)
      into v_cols, v_n
      from jsonb_object_keys(v_new) as k
     where (v_new -> k) is distinct from (v_old -> k);
  else
    v_cols := to_jsonb('*'::text);
    v_n := (select count(*) from jsonb_object_keys(v_new) as k);
  end if;

  insert into public.audit_log (table_name, op, row_id, actor, old_row, new_row, target_user, details)
  values ('admin_users', tg_op, v_user::text, auth.uid(), null, null, v_user,
          jsonb_build_object('source', 'admin_users_trigger',
                             'jwt_sub', auth.uid()::text,
                             'db_role', current_user,
                             'cols', v_cols,
                             'n', v_n));
  return coalesce(new, old);
end $function$;
CREATE OR REPLACE FUNCTION public.admin_users_mirror()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  perform set_config('martiq.admin_mirror','1',true);
  if tg_op = 'DELETE' then
    update public.profiles set is_admin = false where user_id = old.user_id;
    return old;
  end if;
  if tg_op = 'UPDATE' and old.user_id <> new.user_id then
    update public.profiles set is_admin = false where user_id = old.user_id;
  end if;
  update public.profiles set is_admin = true where user_id = new.user_id;
  perform set_config('martiq.admin_mirror','0',true);
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.audit_row_change()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_row  text;
  v_new  jsonb;
  v_old  jsonb;
  v_cols jsonb;
  v_n    int;
begin
  if tg_op = 'DELETE' then
    v_row := old.id::text;
    v_new := to_jsonb(old);
  else
    v_row := new.id::text;
    v_new := to_jsonb(new);
    if tg_op = 'UPDATE' then
      v_old := to_jsonb(old);
    end if;
  end if;

  if tg_op = 'UPDATE' then
    select coalesce(jsonb_agg(k order by k), '[]'::jsonb), count(*)
      into v_cols, v_n
      from jsonb_object_keys(v_new) as k
     where (v_new -> k) is distinct from (v_old -> k);
  else
    v_cols := to_jsonb('*'::text);
    v_n := (select count(*) from jsonb_object_keys(v_new) as k);
  end if;

  insert into public.audit_log (table_name, op, row_id, actor, old_row, new_row, details)
  values (tg_table_name, tg_op, v_row, auth.uid(), null, null,
          jsonb_build_object('cols', v_cols, 'n', v_n));
  return null;
end $function$;
CREATE OR REPLACE FUNCTION public.audit_sensitive_row()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_row  text;
  v_new  jsonb;
  v_old  jsonb;
  v_cols jsonb;
  v_n    int;
begin
  if tg_table_name = 'profiles' then
    v_row := coalesce(new.user_id::text, old.user_id::text);
  else
    v_row := coalesce(new.id::text, old.id::text);
  end if;

  if tg_op = 'DELETE' then
    v_new := to_jsonb(old);
  else
    v_new := to_jsonb(new);
    if tg_op = 'UPDATE' then
      v_old := to_jsonb(old);
    end if;
  end if;

  if tg_op = 'UPDATE' then
    select coalesce(jsonb_agg(k order by k), '[]'::jsonb), count(*)
      into v_cols, v_n
      from jsonb_object_keys(v_new) as k
     where (v_new -> k) is distinct from (v_old -> k);
  else
    v_cols := to_jsonb('*'::text);
    v_n := (select count(*) from jsonb_object_keys(v_new) as k);
  end if;

  insert into public.audit_log (table_name, op, row_id, actor, old_row, new_row, details)
  values (tg_table_name, tg_op, v_row, auth.uid(), null, null,
          jsonb_build_object('cols', v_cols, 'n', v_n));
  return null;
end $function$;
CREATE OR REPLACE FUNCTION public.claim_new_invite(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare
  me uuid := auth.uid();
  mail text; c text := public.invite_norm(p_code);
  attempts int; cid uuid; tok uuid;
begin
  if me is null then return jsonb_build_object('ok', false, 'reason', 'not_signed_in'); end if;
  if public.is_frozen() then raise exception 'not allowed'; end if;

  select u.email into mail from auth.users u where u.id = me;
  if not public.invite_required(mail) then
    return jsonb_build_object('ok', true, 'reason', 'exempt');
  end if;

  delete from public.invite_claim_attempts where user_id = me and at < now() - interval '24 hours';
  select count(*) into attempts from public.invite_claim_attempts where user_id = me and at > now() - interval '1 hour';
  if attempts >= 5 then
    return jsonb_build_object('ok', false, 'reason', 'rate_limited', 'retry_after_seconds', 3600);
  end if;

  if c is null or c = '' then
    insert into public.invite_claim_attempts (user_id, ok) values (me, false);
    return jsonb_build_object('ok', false, 'reason', 'unknown');
  end if;

  update public.invite_codes
     set uses = uses + 1
   where code = c and not revoked and (expires_at is null or expires_at > now())
     and (max_uses is null or uses < max_uses)
  returning id into cid;

  if cid is null then
    insert into public.invite_claim_attempts (user_id, ok) values (me, false);
    return jsonb_build_object('ok', false, 'reason', 'unknown_or_unavailable');
  end if;

  update public.invite_redemptions set superseded_at = now() where user_id = me and superseded_at is null;

  insert into public.invite_redemptions (code_id, user_id, email, signup_email)
  values (cid, me, lower(mail), lower(mail))
  returning claim_token into tok;

  update auth.users set banned_until = null where id = me;

  insert into public.invite_claim_attempts (user_id, ok) values (me, true);
  perform public.log_admin_action('INVITE_RECLAIM', me, c, jsonb_build_object('code', c, 'email', lower(mail)));
  return jsonb_build_object('ok', true, 'reason', 'ok', 'code', c, 'claim_token', tok);
end $function$;
CREATE OR REPLACE FUNCTION public.clean_names()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
begin
  if tg_table_name = 'products' then
    new.name := public.strip_invisible(new.name);
    new.code := public.strip_invisible(new.code);
  elsif tg_table_name in ('customers','suppliers','shops') then
    new.name := public.strip_invisible(new.name);
  elsif tg_table_name = 'returns' then
    new.product_name := public.strip_invisible(new.product_name);
  elsif tg_table_name = 'source_products' then
    new.product_name := public.strip_invisible(new.product_name);
  elsif tg_table_name = 'sales' then
    new.product_name := public.strip_invisible(new.product_name);
  elsif tg_table_name = 'expenses' then
    new.title := public.strip_invisible(new.title);
  elsif tg_table_name = 'profiles' then
    new.shop_name := public.strip_invisible(new.shop_name);
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.create_invite(p_max_uses integer DEFAULT 1, p_expires_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_note text DEFAULT NULL::text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c text; i int := 0; v_exp timestamptz;
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  if p_max_uses is not null and p_max_uses < 1 then raise exception 'max_uses must be 1 or more, or null for unlimited'; end if;
  v_exp := coalesce(p_expires_at, now() + interval '30 days');
  loop
    i := i + 1;
    c := public.invite_random_code();
    begin
      insert into public.invite_codes (code, created_by, max_uses, expires_at, note)
      values (c, auth.uid(), p_max_uses, v_exp, p_note);
      perform public.log_admin_action('INVITE_CREATE', null, c,
        jsonb_build_object('code', c, 'max_uses', p_max_uses, 'expires_at', v_exp, 'note', p_note));
      return c;
    exception when unique_violation then
      if i >= 25 then raise exception 'could not generate a unique code'; end if;
    end;
  end loop;
end $function$;
CREATE OR REPLACE FUNCTION public.delete_my_account()
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare
  uid uuid := auth.uid();
  t text;
  cnt int;
  det jsonb := '{}'::jsonb;
  fails jsonb := '{}'::jsonb;
  n_inv int := 0;
  n_aud int := 0;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if public.is_frozen() then raise exception 'not allowed'; end if;
  perform public.revoke_user_sessions(uid);

  foreach t in array array['stock_moves','returns','sales','expenses','products','source_products','shops','customers','suppliers','notifications','profiles'] loop
    if to_regclass('public.'||t) is not null then
      begin
        execute format('delete from public.%I where user_id = $1', t) using uid;
        get diagnostics cnt = row_count;
        det := det || jsonb_build_object(t, cnt);
      exception when others then
        raise log 'delete_my_account % : %', t, sqlerrm;
        fails := fails || jsonb_build_object(t, sqlstate || ' ' || sqlerrm);
      end;
    end if;
  end loop;

  begin
    delete from public.invite_redemptions where user_id = uid;
    get diagnostics n_inv = row_count;
  exception when others then
    raise log 'delete_my_account invite_redemptions: %', sqlerrm;
    fails := fails || jsonb_build_object('invite_redemptions', sqlstate || ' ' || sqlerrm);
  end;
  begin
    delete from public.invite_claim_attempts where user_id = uid;
  exception when others then
    raise log 'delete_my_account invite_claim_attempts: %', sqlerrm;
    fails := fails || jsonb_build_object('invite_claim_attempts', sqlstate || ' ' || sqlerrm);
  end;

  if fails <> '{}'::jsonb then
    raise exception 'delete_my_account % failed: %', uid, fails::text using errcode = 'MQS04';
  end if;

  perform public.log_admin_action('ACCOUNT_SELF_DELETE', uid, uid::text, det || jsonb_build_object('invite_redemptions', n_inv));

  delete from auth.users where id = uid;

  begin
    update public.audit_log
       set actor = null, target_user = null, row_id = null,
           old_row = case when old_row is not null and old_row::text like '%'||uid::text||'%' then '{"redacted":"account_deleted"}'::jsonb else old_row end,
           new_row = case when new_row is not null and new_row::text like '%'||uid::text||'%' then '{"redacted":"account_deleted"}'::jsonb else new_row end,
           details = case when details is not null and details::text like '%'||uid::text||'%' then '{}'::jsonb else details end
     where actor = uid or target_user = uid or row_id = uid::text
        or (old_row is not null and old_row::text like '%'||uid::text||'%')
        or (new_row is not null and new_row::text like '%'||uid::text||'%')
        or (details is not null and details::text like '%'||uid::text||'%');
    get diagnostics n_aud = row_count;
  exception when others then raise log 'delete_my_account audit anonymise: %', sqlerrm;
  end;

  return true;
end $function$;
CREATE OR REPLACE FUNCTION public.enforce_session_cap()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare keep_ids uuid[]; drop_ids uuid[];
begin
  select array_agg(id) into keep_ids from (
    select id from auth.sessions where user_id = new.user_id order by created_at desc, id desc limit 5
  ) k;
  select array_agg(id) into drop_ids from auth.sessions
   where user_id = new.user_id and (keep_ids is null or not (id = any(keep_ids)));
  if drop_ids is not null then
    delete from auth.refresh_tokens where session_id = any(drop_ids);
    delete from auth.sessions where id = any(drop_ids);
  end if;
  return null;
end $function$;
CREATE OR REPLACE FUNCTION public.generate_invites(p_count integer DEFAULT 1, p_expires_at timestamp with time zone DEFAULT NULL::timestamp with time zone, p_note text DEFAULT NULL::text)
 RETURNS TABLE(invite_code text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare b uuid := gen_random_uuid(); have int := 0; tries int := 0; need int; v_exp timestamptz;
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  if p_count is null or p_count < 1 or p_count > 500 then raise exception 'count must be between 1 and 500'; end if;
  v_exp := coalesce(p_expires_at, now() + interval '30 days');
  while have < p_count loop
    tries := tries + 1;
    need := greatest(p_count - have, 1) * 2;
    insert into public.invite_codes as ic (code, created_by, max_uses, expires_at, note, batch_id)
    select distinct public.invite_random_code(), auth.uid(), 1, v_exp, p_note, b
    from generate_series(1, need)
    limit (p_count - have)
    on conflict on constraint invite_codes_code_key do nothing;
    select count(*) into have from public.invite_codes x where x.batch_id = b;
    if tries >= 12 and have < p_count then raise exception 'could only generate % of % codes', have, p_count; end if;
  end loop;
  perform public.log_admin_action('INVITE_BATCH_CREATE', null, b::text,
    jsonb_build_object('batch_id', b, 'count', have, 'expires_at', v_exp, 'note', p_note));
  return query select x.code from public.invite_codes x where x.batch_id = b order by x.code;
end $function$;
CREATE OR REPLACE FUNCTION public.handle_new_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  insert into public.profiles (user_id, username, shop_name)
  values (new.id,
          coalesce(new.email, new.raw_user_meta_data->>'username', 'user'),
          coalesce(new.raw_user_meta_data->>'shop_name', ''))
  on conflict (user_id) do nothing;
  if new.email_confirmed_at is not null
     and not exists (select 1 from public.admin_users)
     and exists (select 1 from public.invite_exempt_emails e where e.email = lower(coalesce(new.email,''))) then
    insert into public.admin_users (user_id, note) values (new.id, 'bootstrap first exempt user')
    on conflict (user_id) do nothing;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.handle_user_confirmed()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if new.email_confirmed_at is not null and old.email_confirmed_at is null then
    if not exists (select 1 from public.admin_users)
       and exists (select 1 from public.invite_exempt_emails e where e.email = lower(coalesce(new.email,''))) then
      insert into public.admin_users (user_id, note) values (new.id, 'bootstrap on email confirmation')
      on conflict (user_id) do nothing;
    end if;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.invite_exempt_email(p_email text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(public.invite_norm(p_email), '') <> '' and (
    exists (select 1 from public.invite_exempt_emails e where e.email = lower(trim(p_email)))
    or exists (select 1 from auth.users u
               where lower(u.email) = lower(trim(p_email))
                 and exists (select 1 from public.admin_users a where a.user_id = u.id))
  )
$function$;
CREATE OR REPLACE FUNCTION public.invite_gate()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare
  tok text; cod text; ok boolean := false; cid uuid; rid uuid; ruser uuid; remail text; live boolean;
begin
  if not public.invite_required(new.email) then return new; end if;
  if new.email is null or trim(new.email) = '' then
    raise exception 'كود الدعوة مطلوب لإنشاء حساب' using errcode = '42501';
  end if;
  tok := nullif(trim(coalesce(new.raw_user_meta_data ->> 'invite_claim', '')), '');
  cod := nullif(public.invite_norm(coalesce(new.raw_user_meta_data ->> 'invite_code', '')), '');

  if not public.martiq_invite_admit_code('signup', cod, new.email) then
    raise exception 'كود الدعوة غير صالح أو مستخدم من قبل. اطلب كود جديد من مسؤول التطبيق' using errcode = '42501';
  end if;

  if tok is not null and tok ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' then
    select r.email into remail
      from public.invite_redemptions r join public.invite_codes c on c.id = r.code_id
     where r.claim_token = tok::uuid and r.user_id is null and not c.revoked
       and (c.expires_at is null or c.expires_at > now());
    if found then
      if remail is not null and lower(trim(remail)) = lower(trim(new.email)) then return new; end if;
      raise exception 'كود الدعوة غير صالح أو مستخدم من قبل. اطلب كود جديد من مسؤول التطبيق' using errcode = '42501';
    end if;
  end if;

  if cod is not null then
    select r.id, r.user_id, (not c.revoked and (c.expires_at is null or c.expires_at > now())) as live
      into rid, ruser, live
      from public.invite_redemptions r join public.invite_codes c on c.id = r.code_id
     where c.code = cod and lower(coalesce(r.email, '')) = lower(trim(new.email))
     order by r.redeemed_at desc limit 1;
    if rid is not null then
      if not live then
        raise exception 'كود الدعوة غير صالح أو مستخدم من قبل. اطلب كود جديد من مسؤول التطبيق' using errcode = '42501';
      end if;
      if ruser is not null then
        if exists (select 1 from auth.users u where u.id = ruser) then return new; end if;
        raise exception 'كود الدعوة غير صالح أو مستخدم من قبل. اطلب كود جديد من مسؤول التطبيق' using errcode = '42501';
      end if;
      update public.invite_redemptions
         set user_id = new.id, signup_email = lower(new.email), email = coalesce(email, lower(new.email))
       where id = rid and user_id is null;
      return new;
    end if;
    update public.invite_codes set uses = uses + 1
     where code = cod and not revoked and (expires_at is null or expires_at > now())
       and (max_uses is null or uses < max_uses)
    returning id into cid;
    if cid is null then
      raise exception 'كود الدعوة غير صالح أو مستخدم من قبل. اطلب كود جديد من مسؤول التطبيق' using errcode = '42501';
    end if;
    insert into public.invite_redemptions (code_id, user_id, email, signup_email)
    values (cid, new.id, lower(new.email), lower(new.email));
    return new;
  end if;

  select exists (
    select 1 from public.invite_redemptions r join public.invite_codes c on c.id = r.code_id
     where r.user_id is null and lower(coalesce(r.email, '')) = lower(trim(new.email))
       and not c.revoked and (c.expires_at is null or c.expires_at > now())
  ) into ok;
  if ok then return new; end if;
  raise exception 'كود الدعوة غير صالح أو مستخدم من قبل. اطلب كود جديد من مسؤول التطبيق' using errcode = '42501';
end $function$;
CREATE OR REPLACE FUNCTION public.invite_link_user()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare tok text; cod text; rid uuid;
begin
  begin
    if exists (select 1 from public.invite_redemptions where user_id = new.id) then
      return null;
    end if;
    tok := nullif(trim(coalesce(new.raw_user_meta_data ->> 'invite_claim', '')), '');
    cod := nullif(trim(coalesce(new.raw_user_meta_data ->> 'invite_code', '')), '');
    if tok is not null and tok ~ '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$' then
      update public.invite_redemptions
         set user_id = new.id, signup_email = lower(new.email), email = coalesce(email, lower(new.email))
       where claim_token = tok::uuid and user_id is null;
    elsif cod is not null then
      select r.id into rid
        from public.invite_redemptions r join public.invite_codes c on c.id = r.code_id
       where c.code = public.invite_norm(cod) and r.user_id is null
       order by r.redeemed_at
       limit 1;
      if rid is not null then
        update public.invite_redemptions
           set user_id = new.id, signup_email = lower(new.email), email = coalesce(email, lower(new.email))
         where id = rid;
      end if;
    else
      select r.id into rid
        from public.invite_redemptions r
       where r.user_id is null and lower(coalesce(r.email, '')) = lower(trim(new.email))
       order by r.redeemed_at
       limit 1;
      if rid is not null then
        update public.invite_redemptions
           set user_id = new.id, signup_email = lower(new.email)
         where id = rid;
      end if;
    end if;
  exception when others then
    raise log 'invite_link_user for % failed: %', new.id, sqlerrm;
  end;
  return null;
end $function$;
CREATE OR REPLACE FUNCTION public.invite_norm(p_code text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select upper(regexp_replace(coalesce(p_code, ''), '[^A-Za-z0-9]', '', 'g'))
$function$;
CREATE OR REPLACE FUNCTION public.invite_random_code()
 RETURNS text
 LANGUAGE plpgsql
 SET search_path TO 'public', 'extensions'
AS $function$
declare alphabet text := 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; buf bytea; i int; b int; out text := '';
begin
  while length(out) < 12 loop
    buf := extensions.gen_random_bytes(64);
    for i in 0..length(buf) - 1 loop
      b := get_byte(buf, i);
      if b < 224 then
        out := out || substr(alphabet, 1 + (b % 32), 1);
        exit when length(out) >= 12;
      end if;
    end loop;
  end loop;
  return out;
end $function$;
CREATE OR REPLACE FUNCTION public.invite_required(p_email text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
  select not public.invite_exempt_email(p_email)
$function$;
CREATE OR REPLACE FUNCTION public.is_admin()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (select 1 from public.admin_users a where a.user_id = auth.uid());
$function$;
CREATE OR REPLACE FUNCTION public.is_frozen()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$select coalesce((select p.is_frozen from public.profiles p where p.user_id = auth.uid()), false)$function$;
CREATE OR REPLACE FUNCTION public.list_invites()
 RETURNS TABLE(code text, state text, uses integer, max_uses integer, expires_at timestamp with time zone, revoked boolean, note text, batch_id uuid, created_at timestamp with time zone, created_by uuid, used_by uuid, used_email text, signup_email text, used_at timestamp with time zone, email_missing boolean, redemptions jsonb)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  return query
  select c.code,
         case
           when c.revoked then 'revoked'
           when c.max_uses is not null and c.uses >= c.max_uses then 'used'
           when c.expires_at is not null and c.expires_at <= now() then 'expired'
           else 'unused'
         end as state,
         c.uses, c.max_uses, c.expires_at, c.revoked, c.note, c.batch_id, c.created_at, c.created_by,
         (select r.user_id from public.invite_redemptions r where r.code_id = c.id order by r.redeemed_at limit 1),
         (select coalesce(r.email, r.signup_email) from public.invite_redemptions r where r.code_id = c.id order by r.redeemed_at limit 1),
         (select r.signup_email from public.invite_redemptions r where r.code_id = c.id order by r.redeemed_at limit 1),
         (select r.redeemed_at from public.invite_redemptions r where r.code_id = c.id order by r.redeemed_at limit 1),
         exists (select 1 from public.invite_redemptions r where r.code_id = c.id and coalesce(r.email, r.signup_email) is null),
         coalesce((select jsonb_agg(jsonb_build_object('user_id', r.user_id, 'email', r.email, 'signup_email', r.signup_email,
                                                       'redeemed_at', r.redeemed_at, 'superseded_at', r.superseded_at)
                                   order by r.redeemed_at)
                   from public.invite_redemptions r where r.code_id = c.id), '[]'::jsonb)
  from public.invite_codes c
  order by c.created_at desc, c.code;
end $function$;
CREATE OR REPLACE FUNCTION public.log_admin_action(p_action text, p_target_user uuid DEFAULT NULL::uuid, p_subject text DEFAULT NULL::text, p_details jsonb DEFAULT NULL::jsonb)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if not (public.is_admin() or upper(p_action) in ('ACCOUNT_SELF_DELETE','PROFILE_DATA_DELETE','SIGN_OUT_ALL','INVITE_REDEEM','INVITE_RECLAIM')) then
    raise exception 'not allowed' using errcode = '42501';
  end if;
  insert into public.audit_log (table_name, op, row_id, actor, target_user, details)
  values ('admin_actions', upper(p_action), p_subject, auth.uid(), p_target_user, coalesce(p_details, '{}'::jsonb));
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_archive_commit(p_user uuid, p_period text, p_cutoff timestamp with time zone, p_sha256 text, p_bytes integer, p_storage_path text, p_rows jsonb, p_file_rows jsonb, p_file_total integer, p_run_id uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_start timestamptz;
  v_end timestamptz;
  v_now jsonb;
  v_sales int := 0;
  v_moves int := 0;
  v_returns int := 0;
  v_expenses int := 0;
  v_audit int := 0;
  v_total int := 0;
begin
  select b.v_start, b.v_end into v_start, v_end
    from public.martiq_archive_period_bounds(p_period, p_cutoff) b;

  v_now := public.martiq_archive_rowcounts(p_user, p_period, p_cutoff);

  if v_now <> p_rows then
    raise exception 'archive count mismatch for % %: server=% file=%', p_user, p_period, v_now, p_rows
      using errcode = 'MQA01';
  end if;

  begin
    set local session_replication_role = replica;

    delete from public.audit_log a
     where (a.table_name = 'sales' and a.row_id in (
              select s.id::text from public.sales s
               where s.user_id = p_user and s.created_at >= v_start and s.created_at < v_end and s.updated_at < p_cutoff
                 and public.martiq_archive_sale_archivable(s, p_cutoff)))
        or (a.table_name = 'stock_moves' and a.row_id in (
              select m.id::text from public.stock_moves m
               where m.user_id = p_user and m.created_at >= v_start and m.created_at < v_end and m.updated_at < p_cutoff))
        or (a.table_name = 'returns' and a.row_id in (
              select r.id::text from public.returns r
               where r.user_id = p_user and r.created_at >= v_start and r.created_at < v_end and r.updated_at < p_cutoff))
        or (a.table_name = 'expenses' and a.row_id in (
              select e.id::text from public.expenses e
               where e.user_id = p_user and e.created_at >= v_start and e.created_at < v_end and e.updated_at < p_cutoff));
    get diagnostics v_audit = row_count;

    delete from public.returns r
     where r.user_id = p_user and r.created_at >= v_start and r.created_at < v_end and r.updated_at < p_cutoff;
    get diagnostics v_returns = row_count;

    delete from public.sales s
     where s.user_id = p_user and s.created_at >= v_start and s.created_at < v_end and s.updated_at < p_cutoff
       and public.martiq_archive_sale_archivable(s, p_cutoff);
    get diagnostics v_sales = row_count;

    delete from public.stock_moves m
     where m.user_id = p_user and m.created_at >= v_start and m.created_at < v_end and m.updated_at < p_cutoff;
    get diagnostics v_moves = row_count;

    delete from public.expenses e
     where e.user_id = p_user and e.created_at >= v_start and e.created_at < v_end and e.updated_at < p_cutoff;
    get diagnostics v_expenses = row_count;

    set local session_replication_role = origin;
  exception when others then
    set local session_replication_role = origin;
    raise;
  end;

  v_total := v_sales + v_moves + v_returns + v_expenses;

  insert into public.archive_batches
    (user_id, period, cutoff, rows_by_table, rows_total, bytes, sha256, storage_path, verified_at, deleted_at, run_id)
  values
    (p_user, p_period, p_cutoff, p_file_rows, p_file_total, p_bytes, p_sha256, p_storage_path, now(), now(), p_run_id)
  on conflict (user_id, period) do update
    set rows_by_table = excluded.rows_by_table,
        rows_total    = excluded.rows_total,
        bytes         = excluded.bytes,
        sha256        = excluded.sha256,
        storage_path  = excluded.storage_path,
        verified_at   = excluded.verified_at,
        deleted_at    = excluded.deleted_at,
        run_id        = excluded.run_id,
        updated_at    = now();

  insert into public.audit_log (table_name, op, row_id, actor, details)
  values ('archive_batches', 'ARCHIVE', p_user::text, auth.uid(),
          jsonb_build_object('period', p_period, 'file_rows', p_file_rows, 'file_total', p_file_total, 'deleted',
                             jsonb_build_object('sales', v_sales, 'stock_moves', v_moves,
                                                'returns', v_returns, 'expenses', v_expenses,
                                                'audit_log', v_audit),
                             'sha256', p_sha256, 'bytes', p_bytes, 'path', p_storage_path));

  return jsonb_build_object('user_id', p_user, 'period', p_period,
                            'deleted', jsonb_build_object('sales', v_sales, 'stock_moves', v_moves,
                                                          'returns', v_returns, 'expenses', v_expenses,
                                                          'audit_log', v_audit),
                            'sha256', p_sha256, 'storage_path', p_storage_path);
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_archive_export(p_user uuid, p_period text, p_cutoff timestamp with time zone)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare
  v_start timestamptz;
  v_end timestamptz;
  v_sales jsonb;
  v_moves jsonb;
  v_returns jsonb;
  v_expenses jsonb;
  v_audit jsonb;
  v_checksums jsonb;
begin
  select b.v_start, b.v_end into v_start, v_end
    from public.martiq_archive_period_bounds(p_period, p_cutoff) b;

  select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at, t.id), '[]'::jsonb) into v_sales
    from (select s.* from public.sales s
           where s.user_id = p_user and s.created_at >= v_start and s.created_at < v_end
             and public.martiq_archive_sale_archivable(s, p_cutoff)) t;

  select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at, t.id), '[]'::jsonb) into v_moves
    from (select m.* from public.stock_moves m
           where m.user_id = p_user and m.created_at >= v_start and m.created_at < v_end) t;

  select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at, t.id), '[]'::jsonb) into v_returns
    from (select r.* from public.returns r
           where r.user_id = p_user and r.created_at >= v_start and r.created_at < v_end) t;

  select coalesce(jsonb_agg(to_jsonb(t) order by t.created_at, t.id), '[]'::jsonb) into v_expenses
    from (select e.* from public.expenses e
           where e.user_id = p_user and e.created_at >= v_start and e.created_at < v_end) t;

  select coalesce(jsonb_agg(to_jsonb(a) order by a.at, a.id), '[]'::jsonb) into v_audit
    from public.audit_log a
   where (a.table_name = 'sales' and a.row_id in (select x->>'id' from jsonb_array_elements(v_sales) x))
      or (a.table_name = 'stock_moves' and a.row_id in (select x->>'id' from jsonb_array_elements(v_moves) x))
      or (a.table_name = 'returns' and a.row_id in (select x->>'id' from jsonb_array_elements(v_returns) x))
      or (a.table_name = 'expenses' and a.row_id in (select x->>'id' from jsonb_array_elements(v_expenses) x));

  select jsonb_build_object(
           'sales_revenue', (select coalesce(sum((x->>'revenue')::numeric), 0) from jsonb_array_elements(v_sales) x),
           'sales_qty', (select coalesce(sum((x->>'qty')::numeric), 0) from jsonb_array_elements(v_sales) x),
           'sales_gross_profit', (select coalesce(sum((x->>'gross_profit')::numeric), 0) from jsonb_array_elements(v_sales) x),
           'stock_total_cost', (select coalesce(sum((x->>'total_cost')::numeric), 0) from jsonb_array_elements(v_moves) x),
           'expenses_amount', (select coalesce(sum((x->>'amount')::numeric), 0) from jsonb_array_elements(v_expenses) x))
    into v_checksums;

  return jsonb_build_object(
    'schema_version', 1,
    'app', 'MartIQ',
    'user_id', p_user,
    'period', p_period,
    'cutoff', p_cutoff,
    'period_start', v_start,
    'period_end', v_end,
    'exported_at', now(),
    'counts', jsonb_build_object(
      'sales', jsonb_array_length(v_sales),
      'stock_moves', jsonb_array_length(v_moves),
      'returns', jsonb_array_length(v_returns),
      'expenses', jsonb_array_length(v_expenses),
      'audit_log', jsonb_array_length(v_audit)),
    'checksums', v_checksums,
    'tables', jsonb_build_object(
      'sales', v_sales,
      'stock_moves', v_moves,
      'returns', v_returns,
      'expenses', v_expenses,
      'audit_log', v_audit));
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_archive_period_bounds(p_period text, p_cutoff timestamp with time zone, OUT v_start timestamp with time zone, OUT v_end timestamp with time zone)
 RETURNS record
 LANGUAGE sql
 IMMUTABLE
AS $function$
  select ((p_period || '-01')::timestamp at time zone 'UTC'),
         least((((p_period || '-01')::timestamp + interval '1 month') at time zone 'UTC'), p_cutoff);
$function$;
CREATE OR REPLACE FUNCTION public.martiq_archive_plan(p_cutoff timestamp with time zone, p_user uuid DEFAULT NULL::uuid)
 RETURNS TABLE(user_id uuid, period text, sales integer, stock_moves integer, returns integer, expenses integer, total integer)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
with src as (
  select s.user_id, to_char(date_trunc('month', s.created_at at time zone 'UTC'), 'YYYY-MM') as period, 'sales'::text as t
    from public.sales s
   where s.created_at < p_cutoff and s.updated_at < p_cutoff and (p_user is null or s.user_id = p_user)
     and public.martiq_archive_sale_archivable(s, p_cutoff)
  union all
  select m.user_id, to_char(date_trunc('month', m.created_at at time zone 'UTC'), 'YYYY-MM'), 'stock_moves'
    from public.stock_moves m
   where m.created_at < p_cutoff and m.updated_at < p_cutoff and (p_user is null or m.user_id = p_user)
  union all
  select r.user_id, to_char(date_trunc('month', r.created_at at time zone 'UTC'), 'YYYY-MM'), 'returns'
    from public.returns r
   where r.created_at < p_cutoff and r.updated_at < p_cutoff and (p_user is null or r.user_id = p_user)
  union all
  select e.user_id, to_char(date_trunc('month', e.created_at at time zone 'UTC'), 'YYYY-MM'), 'expenses'
    from public.expenses e
   where e.created_at < p_cutoff and e.updated_at < p_cutoff and (p_user is null or e.user_id = p_user)
)
select src.user_id, src.period,
       count(*) filter (where src.t = 'sales')::int,
       count(*) filter (where src.t = 'stock_moves')::int,
       count(*) filter (where src.t = 'returns')::int,
       count(*) filter (where src.t = 'expenses')::int,
       count(*)::int
  from src
 group by src.user_id, src.period
 order by src.user_id, src.period;
$function$;
CREATE OR REPLACE FUNCTION public.martiq_archive_rowcounts(p_user uuid, p_period text, p_cutoff timestamp with time zone)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
with b as (select * from public.martiq_archive_period_bounds(p_period, p_cutoff)),
s as (
  select s.id from public.sales s, b
   where s.user_id = p_user and s.created_at >= b.v_start and s.created_at < b.v_end and s.updated_at < p_cutoff
     and public.martiq_archive_sale_archivable(s, p_cutoff)
),
m as (
  select m.id from public.stock_moves m, b
   where m.user_id = p_user and m.created_at >= b.v_start and m.created_at < b.v_end and m.updated_at < p_cutoff
),
r as (
  select r.id from public.returns r, b
   where r.user_id = p_user and r.created_at >= b.v_start and r.created_at < b.v_end and r.updated_at < p_cutoff
),
e as (
  select e.id from public.expenses e, b
   where e.user_id = p_user and e.created_at >= b.v_start and e.created_at < b.v_end and e.updated_at < p_cutoff
),
a as (
  select au.id from public.audit_log au
   where (au.table_name = 'sales' and au.row_id in (select id::text from s))
      or (au.table_name = 'stock_moves' and au.row_id in (select id::text from m))
      or (au.table_name = 'returns' and au.row_id in (select id::text from r))
      or (au.table_name = 'expenses' and au.row_id in (select id::text from e))
)
select jsonb_build_object(
  'sales', (select count(*) from s),
  'stock_moves', (select count(*) from m),
  'returns', (select count(*) from r),
  'expenses', (select count(*) from e),
  'audit_log', (select count(*) from a));
$function$;
CREATE OR REPLACE FUNCTION public.martiq_archive_sale_archivable(p_sales sales, p_cutoff timestamp with time zone)
 RETURNS boolean
 LANGUAGE sql
 STABLE
AS $function$
  select not exists (
    select 1 from public.returns r
     where r.user_id = p_sales.user_id and r.code = p_sales.code and r.created_at >= p_cutoff
  );
$function$;
CREATE OR REPLACE FUNCTION public.martiq_archive_trigger(p_dry_run boolean DEFAULT false)
 RETURNS bigint
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'net'
AS $function$
declare
  v_secret text;
  v_id bigint;
begin
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'martiq_archive_secret';
  if v_secret is null then
    raise exception 'martiq_archive_secret missing from vault';
  end if;
  select net.http_post(
    url := 'https://ivjhfwuczxpcehmlxjle.supabase.co/functions/v1/archive-run' || case when p_dry_run then '?dry_run=1' else '' end,
    headers := jsonb_build_object('content-type', 'application/json', 'x-archive-key', v_secret),
    body := jsonb_build_object('source', 'pg_cron', 'dry_run', p_dry_run),
    timeout_milliseconds := 300000
  ) into v_id;
  return v_id;
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_auth_send_admit(p_email text, p_ip text, p_kind text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_now timestamptz := clock_timestamp();
  v_e text; v_att int; v_ws timestamptz; v_wait int;
  c_addr_hour constant int := 5;
  c_addr_day  constant int := 20;
  c_ip_hour   constant int := 20;
  c_ip_day    constant int := 60;
begin
  if p_email is null or length(trim(p_email)) < 3 then
    return jsonb_build_object('ok', false, 'retry_after', 60, 'why', 'no_email');
  end if;
  v_e := lower(trim(p_email));
  delete from martiq_auth_private.send_rate where window_start < v_now - interval '2 days';

  -- per address, 1 hour
  insert into martiq_auth_private.send_rate as t(key, window_start, attempts)
    values ('send:h:addr:' || encode(sha256(convert_to(v_e, 'UTF8')), 'hex'), v_now, 1)
    on conflict (key) do update set
      attempts = case when t.window_start < v_now - interval '1 hour' then 1 else t.attempts + 1 end,
      window_start = case when t.window_start < v_now - interval '1 hour' then v_now else t.window_start end
    returning attempts, window_start into v_att, v_ws;
  if v_att > c_addr_hour then
    return jsonb_build_object('ok', false, 'retry_after', greatest(1, extract(epoch from (v_ws + interval '1 hour' - v_now))::int), 'why', 'addr_hour');
  end if;

  -- per address, 1 day
  insert into martiq_auth_private.send_rate as t(key, window_start, attempts)
    values ('send:d:addr:' || encode(sha256(convert_to(v_e, 'UTF8')), 'hex'), v_now, 1)
    on conflict (key) do update set
      attempts = case when t.window_start < v_now - interval '1 day' then 1 else t.attempts + 1 end,
      window_start = case when t.window_start < v_now - interval '1 day' then v_now else t.window_start end
    returning attempts, window_start into v_att, v_ws;
  if v_att > c_addr_day then
    return jsonb_build_object('ok', false, 'retry_after', greatest(1, extract(epoch from (v_ws + interval '1 day' - v_now))::int), 'why', 'addr_day');
  end if;

  if p_ip is not null and length(trim(p_ip)) > 0 then
    -- per IP, 1 hour
    insert into martiq_auth_private.send_rate as t(key, window_start, attempts)
      values ('send:h:ip:' || encode(sha256(convert_to(trim(p_ip), 'UTF8')), 'hex'), v_now, 1)
      on conflict (key) do update set
        attempts = case when t.window_start < v_now - interval '1 hour' then 1 else t.attempts + 1 end,
        window_start = case when t.window_start < v_now - interval '1 hour' then v_now else t.window_start end
      returning attempts, window_start into v_att, v_ws;
    if v_att > c_ip_hour then
      return jsonb_build_object('ok', false, 'retry_after', greatest(1, extract(epoch from (v_ws + interval '1 hour' - v_now))::int), 'why', 'ip_hour');
    end if;
    -- per IP, 1 day
    insert into martiq_auth_private.send_rate as t(key, window_start, attempts)
      values ('send:d:ip:' || encode(sha256(convert_to(trim(p_ip), 'UTF8')), 'hex'), v_now, 1)
      on conflict (key) do update set
        attempts = case when t.window_start < v_now - interval '1 day' then 1 else t.attempts + 1 end,
        window_start = case when t.window_start < v_now - interval '1 day' then v_now else t.window_start end
      returning attempts, window_start into v_att, v_ws;
    if v_att > c_ip_day then
      return jsonb_build_object('ok', false, 'retry_after', greatest(1, extract(epoch from (v_ws + interval '1 day' - v_now))::int), 'why', 'ip_day');
    end if;
  end if;

  return jsonb_build_object('ok', true, 'retry_after', 0);
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_claim_stock(p_items jsonb)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid := auth.uid(); it jsonb; n int := 0; c int; v_qty numeric;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if public.is_frozen() then raise exception 'not allowed'; end if;
  if not public.access_allowed() then raise exception 'not allowed' using errcode = 'MQS03'; end if;
  if not public.stock_is_server(uid) then
    raise exception 'المخزون على السيرفر لسه مش متفعّل للحساب ده' using errcode = 'MQS03';
  end if;
  if p_items is null or jsonb_typeof(p_items) <> 'array' then
    raise exception 'الصيغة غلط' using errcode = 'MQS03';
  end if;
  perform set_config('martiq.stock_write','1',true);
  for it in select * from jsonb_array_elements(p_items) loop
    v_qty := (it->>'qty')::numeric;
    if v_qty is not null then
      if v_qty = 'NaN'::numeric then
        raise exception 'الكمية لازم تكون رقم، مش NaN' using errcode = 'MQS01';
      end if;
      if v_qty < 0 then
        raise exception 'الكمية لازم تكون صفر أو أكبر: القيمة المطلوبة %', v_qty using errcode = 'MQS01';
      end if;
      if v_qty > 1000000000000 then
        raise exception 'الكمية أكبر من الحد المسموح: القيمة المطلوبة %', v_qty using errcode = 'MQS01';
      end if;
    end if;
    update public.products
       set quantity = coalesce(v_qty, quantity), stock_claimed_at = now()
     where user_id = uid and code = (it->>'code') and stock_claimed_at is null;
    get diagnostics c = row_count;
    n := n + c;
  end loop;
  perform set_config('martiq.stock_write','0',true);
  return jsonb_build_object('ok', true, 'claimed', n);
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_enable_server_stock()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid := auth.uid(); n int := 0;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if public.is_frozen() then raise exception 'not allowed'; end if;
  if not public.access_allowed() then raise exception 'not allowed' using errcode = 'MQS03'; end if;
  update public.profiles
     set stock_model = 'server', stock_epoch = coalesce(stock_epoch, now())
   where user_id = uid and stock_model <> 'server';
  get diagnostics n = row_count;
  return jsonb_build_object('ok', true, 'changed', n,
    'epoch', (select stock_epoch from public.profiles where user_id = uid));
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_invite_admit_code(p_scope text, p_code text, p_email text DEFAULT NULL::text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_att int; v_now timestamptz := clock_timestamp(); v_key text;
begin
  delete from martiq_auth_private.invite_rate where window_start < v_now - interval '1 day';

  -- per code: 10 attempts per 10 minutes, whether the code exists or not.
  -- IP is deliberately not part of the key: x-forwarded-for, cf-connecting-ip and x-real-ip
  -- all reach the database exactly as the client sent them, so any per-IP counter is bypassable.
  if p_code is not null and p_code <> '' then
    v_key := coalesce(p_scope, 'invite') || ':code:' || encode(sha256(convert_to(public.invite_norm(p_code), 'UTF8')), 'hex');
    insert into martiq_auth_private.invite_rate(key, window_start, attempts)
      values (v_key, v_now, 1)
      on conflict (key) do update
        set attempts = case when martiq_auth_private.invite_rate.window_start < v_now - interval '10 minutes' then 1 else martiq_auth_private.invite_rate.attempts + 1 end,
            window_start = case when martiq_auth_private.invite_rate.window_start < v_now - interval '10 minutes' then v_now else martiq_auth_private.invite_rate.window_start end
      returning attempts into v_att;
    if v_att > 10 then return false; end if;
  end if;

  -- per address: 10 attempts per 10 minutes, where the caller gave one
  if p_email is not null and p_email <> '' then
    v_key := coalesce(p_scope, 'invite') || ':email:' || encode(sha256(convert_to(lower(btrim(p_email)), 'UTF8')), 'hex');
    insert into martiq_auth_private.invite_rate(key, window_start, attempts)
      values (v_key, v_now, 1)
      on conflict (key) do update
        set attempts = case when martiq_auth_private.invite_rate.window_start < v_now - interval '10 minutes' then 1 else martiq_auth_private.invite_rate.attempts + 1 end,
            window_start = case when martiq_auth_private.invite_rate.window_start < v_now - interval '10 minutes' then v_now else martiq_auth_private.invite_rate.window_start end
      returning attempts into v_att;
    if v_att > 10 then return false; end if;
  end if;

  return true;
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_invite_fail(p_scope text, p_code text, p_email text DEFAULT NULL::text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_now timestamptz := clock_timestamp(); v_key text; v_att int; v_g int;
begin
  delete from martiq_auth_private.invite_rate where window_start < v_now - interval '1 day';
  insert into martiq_auth_private.invite_rate(key, window_start, attempts)
    values ('fail:global', v_now, 1)
    on conflict (key) do update
      set attempts = case when martiq_auth_private.invite_rate.window_start < v_now - interval '1 minute' then 1 else martiq_auth_private.invite_rate.attempts + 1 end,
          window_start = case when martiq_auth_private.invite_rate.window_start < v_now - interval '1 minute' then v_now else martiq_auth_private.invite_rate.window_start end
    returning attempts into v_g;
  if v_g > 200 then return false; end if;
  if p_code is not null and p_code <> '' then
    v_key := coalesce(p_scope,'invite') || ':fail:code:' || encode(sha256(convert_to(public.invite_norm(p_code),'UTF8')),'hex');
    insert into martiq_auth_private.invite_rate(key, window_start, attempts)
      values (v_key, v_now, 1)
      on conflict (key) do update
        set attempts = case when martiq_auth_private.invite_rate.window_start < v_now - interval '10 minutes' then 1 else martiq_auth_private.invite_rate.attempts + 1 end,
            window_start = case when martiq_auth_private.invite_rate.window_start < v_now - interval '10 minutes' then v_now else martiq_auth_private.invite_rate.window_start end
      returning attempts into v_att;
    if v_att > 10 then return false; end if;
  end if;
  return true;
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_login_finish(p_id uuid, p_outcome text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_email text;
  v_ip_key text;
  v_key text;
  v_now timestamptz;
  v_fails integer;
  v_first timestamptz;
  v_lock timestamptz;
  v_ip_fails integer;
begin
  if p_outcome is null or p_outcome not in ('success','failure','unavailable') then raise exception 'Invalid outcome'; end if;
  select email, ip_key into v_email, v_ip_key from martiq_auth_private.login_reservation where id = p_id;
  if not found then return jsonb_build_object('result', 'expired'); end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_email, 847326901));
  v_now := clock_timestamp();
  delete from martiq_auth_private.login_reservation where id = p_id and expires_at > v_now;
  if not found then return jsonb_build_object('result', 'expired'); end if;
  v_key := 'martiq:v2:' || encode(sha256(convert_to(v_email, 'UTF8')), 'hex');
  if p_outcome = 'success' then
    delete from public.login_attempts where email_key = v_key;
    delete from public.login_throttle where email = v_key;
  elsif p_outcome = 'failure' then
    insert into public.login_attempts(email_key, created_at) values (v_key, v_now);
    select count(*), min(created_at) into v_fails, v_first from public.login_attempts where email_key = v_key;
    if v_fails >= 10 then v_lock := v_now + interval '1 hour'; end if;
    insert into public.login_throttle(email, fails, first_fail_at, locked_until, lock_level, updated_at)
      values (v_key, v_fails, v_first, v_lock, case when v_lock is null then 0 else 1 end, v_now)
      on conflict (email) do update set fails = excluded.fails, first_fail_at = excluded.first_fail_at,
        locked_until = excluded.locked_until, lock_level = excluded.lock_level, updated_at = excluded.updated_at;
  end if;
  if v_ip_key is not null then
    if p_outcome = 'failure' then
      insert into public.login_ip_attempts(ip_key, created_at) values (v_ip_key, v_now);
      select count(*) into v_ip_fails from public.login_ip_attempts
        where ip_key = v_ip_key and created_at > v_now - interval '10 minutes';
      insert into public.login_ip_throttle(ip_key, fails, window_started_at, updated_at)
        values (v_ip_key, v_ip_fails, v_now, v_now)
        on conflict (ip_key) do update set fails = excluded.fails, updated_at = excluded.updated_at;
    else
      delete from public.login_ip_attempts where ip_key = v_ip_key and created_at < v_now - interval '1 hour';
    end if;
  end if;
  return jsonb_build_object('result', 'finished');
end;
$function$;
CREATE OR REPLACE FUNCTION public.martiq_login_ip_key(p_ip text)
 RETURNS text
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO ''
AS $function$
declare
  v text;
  a inet;
begin
  if p_ip is null then
    return null;
  end if;
  v := pg_catalog.btrim(p_ip);
  if v = '' or pg_catalog.char_length(v) > 64 then
    return null;
  end if;
  if pg_catalog.strpos(v, '::ffff:') = 1 then
    v := pg_catalog.substr(v, 8);
  end if;
  begin
    a := v::inet;
  exception when others then
    return null;
  end;
  if pg_catalog.family(a) = 6 then
    a := pg_catalog.set_masklen(a, 64);
  else
    a := pg_catalog.set_masklen(a, 32);
  end if;
  -- network() keeps the mask (host() would drop it), so every address inside
  -- one /64 hashes to the same bucket.
  return 'martiq:ip:' || pg_catalog.encode(
    pg_catalog.sha256(pg_catalog.convert_to(pg_catalog.network(a)::text, 'UTF8')),
    'hex');
end;
$function$;
CREATE OR REPLACE FUNCTION public.martiq_login_reserve(p_email text, p_ip text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_now timestamptz;
  v_id uuid;
  v_key text;
  v_lock timestamptz;
  v_pending integer;
  v_fails integer;
  v_ip_key text;
  v_ip_fails integer;
  v_ip_block timestamptz;
begin
  if p_email is null or char_length(p_email) > 254 or p_email <> lower(btrim(p_email)) or position('@' in p_email) < 2 then
    raise exception 'Invalid email';
  end if;
  v_ip_key := public.martiq_login_ip_key(p_ip);
  v_now := clock_timestamp();
  if v_ip_key is not null then
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_ip_key, 918273645));
    select blocked_until into v_ip_block from public.login_ip_throttle where ip_key = v_ip_key;
    if v_ip_block > v_now then
      return jsonb_build_object('result', 'blocked_ip',
        'remaining_seconds', ceil(extract(epoch from v_ip_block - v_now))::integer);
    end if;
    delete from public.login_ip_attempts where ip_key = v_ip_key and created_at < v_now - interval '1 hour';
    select count(*) into v_ip_fails from public.login_ip_attempts
      where ip_key = v_ip_key and created_at > v_now - interval '10 minutes';
    if v_ip_fails >= 30 then
      insert into public.login_ip_throttle(ip_key, fails, window_started_at, blocked_until, updated_at)
        values (v_ip_key, v_ip_fails, v_now, v_now + interval '10 minutes', v_now)
        on conflict (ip_key) do update set fails = excluded.fails,
          blocked_until = excluded.blocked_until, updated_at = excluded.updated_at;
      delete from public.login_ip_attempts where ip_key = v_ip_key;
      return jsonb_build_object('result', 'blocked_ip', 'remaining_seconds', 600);
    end if;
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_email, 847326901));
  v_key := 'martiq:v2:' || encode(sha256(convert_to(p_email, 'UTF8')), 'hex');
  select locked_until into v_lock from public.login_throttle where email = v_key;
  if v_lock > v_now then
    return jsonb_build_object('result', 'locked', 'remaining_seconds', ceil(extract(epoch from v_lock - v_now))::integer);
  end if;
  if v_lock is not null then
    delete from public.login_attempts where email_key = v_key and created_at <= v_lock;
    delete from public.login_throttle where email = v_key;
  end if;
  select count(*) into v_fails from (select 1 from public.login_attempts where email_key = v_key limit 10) as failures;
  select count(*) into v_pending from martiq_auth_private.login_reservation where email = p_email and expires_at > v_now;
  if v_fails + v_pending >= 10 then return jsonb_build_object('result', 'busy'); end if;
  delete from martiq_auth_private.login_reservation where id in (
    select id from martiq_auth_private.login_reservation where expires_at <= v_now
    order by expires_at limit 50 for update skip locked
  );
  insert into martiq_auth_private.login_reservation(email, expires_at, ip_key)
    values (p_email, v_now + interval '90 seconds', v_ip_key) returning id into v_id;
  return jsonb_build_object('result', 'admitted', 'id', v_id);
end;
$function$;
CREATE OR REPLACE FUNCTION public.martiq_purge_old_data(p_dry_run boolean DEFAULT true)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_attempts int; v_throttle int; v_audit int; v_deleted int; v_claims int;
  v_cut_attempts timestamptz := now() - interval '30 days';
  v_cut_throttle timestamptz := now() - interval '7 days';
  v_cut_audit timestamptz := now() - interval '14 days';
  v_cut_deleted timestamptz := now() - interval '365 days';
  v_cut_claims timestamptz := now() - interval '90 days';
begin
  select count(*) into v_attempts from public.login_attempts where created_at < v_cut_attempts;
  select count(*) into v_throttle from public.login_throttle where locked_until is null or locked_until < v_cut_throttle;
  select count(*) into v_audit from public.audit_log where at < v_cut_audit;
  select count(*) into v_deleted from public.deleted_accounts where deleted_at < v_cut_deleted;
  select count(*) into v_claims from public.invite_claim_attempts where at < v_cut_claims;

  if not p_dry_run then
    delete from public.login_attempts where created_at < v_cut_attempts;
    delete from public.login_throttle where locked_until is null or locked_until < v_cut_throttle;
    delete from public.audit_log where at < v_cut_audit;
    delete from public.deleted_accounts where deleted_at < v_cut_deleted;
    delete from public.invite_claim_attempts where at < v_cut_claims;
  end if;

  return jsonb_build_object(
    'dry_run', p_dry_run,
    'deleted_or_matched', jsonb_build_object(
      'login_attempts', v_attempts,
      'login_throttle', v_throttle,
      'audit_log', v_audit,
      'deleted_accounts', v_deleted,
      'invite_claim_attempts', v_claims),
    'retention_days', jsonb_build_object(
      'login_attempts', 30, 'login_throttle', 7, 'audit_log', 14,
      'deleted_accounts', 365, 'invite_claim_attempts', 90),
    'ran_at', now());
end $function$;
CREATE OR REPLACE FUNCTION public.martiq_signup_precheck(p_email text, p_code text DEFAULT NULL::text, p_claim text DEFAULT NULL::text)
 RETURNS text
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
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
$function$;
CREATE OR REPLACE FUNCTION public.martiq_signup_rollback(p_user uuid, p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  cid uuid;
  del int := 0;
  freed boolean := false;
begin
  if p_user is null then
    return jsonb_build_object('ok', false, 'reason', 'no_user');
  end if;
  select r.code_id into cid
    from public.invite_redemptions r
    join public.invite_codes c on c.id = r.code_id
   where r.user_id = p_user
     and (p_code is null or c.code = public.invite_norm(coalesce(p_code, '')))
   order by r.redeemed_at desc
   limit 1;
  delete from public.invite_redemptions where user_id = p_user;
  get diagnostics del = row_count;
  if cid is not null then
    update public.invite_codes set uses = greatest(coalesce(uses, 0) - 1, 0) where id = cid;
    freed := true;
  end if;
  delete from public.profiles where user_id = p_user;
  return jsonb_build_object('ok', true, 'redemptions_deleted', del, 'code_freed', freed);
end $function$;
CREATE OR REPLACE FUNCTION public.my_invite_status()
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare me uuid := auth.uid(); mail text; r record;
begin
  if me is null then
    return jsonb_build_object('valid', false, 'reason', 'not_signed_in', 'code', null);
  end if;
  select u.email into mail from auth.users u where u.id = me;
  if not public.invite_required(mail) then
    return jsonb_build_object('valid', true, 'reason', 'exempt', 'code', null);
  end if;
  select c.code, c.revoked, c.expires_at, r2.superseded_at
    into r
    from public.invite_redemptions r2 join public.invite_codes c on c.id = r2.code_id
   where r2.user_id = me and r2.superseded_at is null
   order by r2.redeemed_at desc
   limit 1;
  if r.code is null then
    return jsonb_build_object('valid', true, 'reason', 'no_invite', 'code', null);
  end if;
  if r.revoked then
    return jsonb_build_object('valid', false, 'reason', 'revoked', 'code', r.code);
  end if;
  if r.expires_at is not null and r.expires_at <= now() then
    return jsonb_build_object('valid', false, 'reason', 'expired', 'code', r.code);
  end if;
  return jsonb_build_object('valid', true, 'reason', 'ok', 'code', r.code);
end $function$;
CREATE OR REPLACE FUNCTION public.products_check_shop()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is not null then
    if tg_op = 'INSERT' then
      new.created_by := auth.uid();
    end if;
    new.updated_by := auth.uid();
  end if;
  if new.shop_id is not null then
    if not exists (select 1 from public.shops s where s.id = new.shop_id and s.user_id = new.user_id) then
      raise exception 'invalid shop for this account' using errcode = '42501';
    end if;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.products_guard_quantity()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if coalesce(current_setting('martiq.stock_write', true), '0') = '1' then
    return new;
  end if;
  if tg_op = 'UPDATE' and not public.stock_is_server(new.user_id) then
    return new;
  end if;
  if tg_op = 'UPDATE' then
    new.quantity := old.quantity;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.products_set_actor()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
begin
  if auth.uid() is not null then
    if tg_op = 'INSERT' then
      new.created_by := auth.uid();
    else
      new.created_by := old.created_by;
    end if;
    new.updated_by := auth.uid();
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.profiles_delete_my_data()
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare uid uuid := auth.uid(); t text; cnt int; n_aud int := 0; det jsonb := '{}'::jsonb;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if public.is_frozen() then raise exception 'not allowed'; end if;
  if not public.access_allowed() then raise exception 'not allowed'; end if;
  foreach t in array array['source_products','returns','sales','stock_moves','expenses','customers','suppliers','products','shops','notifications'] loop
    if to_regclass('public.'||t) is not null then
      begin
        execute format('delete from public.%I where user_id = $1', t) using uid;
        get diagnostics cnt = row_count;
        det := det || jsonb_build_object(t, cnt);
      exception when others then raise log 'profiles_delete_my_data % : %', t, sqlerrm;
      end;
    end if;
  end loop;
  -- the payloads must not outlive the data: keep the event, drop what it held
  begin
    update public.audit_log
       set old_row = case when old_row is not null then '{"redacted":"data_wiped"}'::jsonb else old_row end,
           new_row = case when new_row is not null then '{"redacted":"data_wiped"}'::jsonb else new_row end,
           details = case when details is not null and details::text like '%'||uid::text||'%' then '{}'::jsonb else details end
     where old_row::text like '%'||uid::text||'%'
        or new_row::text like '%'||uid::text||'%';
    get diagnostics n_aud = row_count;
  exception when others then raise log 'profiles_delete_my_data audit redact: %', sqlerrm;
  end;

  perform public.log_admin_action('PROFILE_DATA_DELETE', uid, uid::text, det);
end $function$;
CREATE OR REPLACE FUNCTION public.profiles_guard_flags()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if coalesce(current_setting('martiq.admin_mirror', true), '0') = '1' then
    return new;
  end if;
  if auth.uid() is null then
    return new;
  end if;
  if public.is_admin() then
    return new;
  end if;
  if tg_op = 'INSERT' then
    if coalesce(new.is_admin,false) or coalesce(new.is_frozen,false) or coalesce(new.is_deleted,false) then
      raise exception 'not allowed';
    end if;
  else
    if new.is_admin is distinct from old.is_admin
       or new.is_frozen is distinct from old.is_frozen
       or new.is_deleted is distinct from old.is_deleted then
      raise exception 'not allowed';
    end if;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.redeem_invite(p_code text, p_email text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare c text := public.invite_norm(p_code); cid uuid; tok uuid; mail text; n int; bound_email text;
begin
  if public.is_frozen() then raise exception 'not allowed'; end if;
  if c is null or c = '' or length(c) > 32 then
    perform public.martiq_invite_fail('redeem', c);
    return jsonb_build_object('ok', false, 'reason', 'unknown');
  end if;
  mail := nullif(lower(trim(coalesce(p_email, ''))), '');
  if mail is not null and (position('@' in mail) < 2 or length(mail) > 254) then mail := null; end if;
  if mail is null then
    perform public.martiq_invite_fail('redeem', c);
    return jsonb_build_object('ok', false, 'reason', 'email_required');
  end if;
  select r.claim_token into tok
    from public.invite_redemptions r join public.invite_codes k on k.id = r.code_id
   where k.code = c and r.user_id is null
     and coalesce(r.email, '') = mail
     and not k.revoked and (k.expires_at is null or k.expires_at > now())
   order by r.redeemed_at desc limit 1;
  if tok is not null then
    return jsonb_build_object('ok', true, 'claim_token', tok, 'code', c, 'email', mail, 'reused', true);
  end if;
  select id into cid from public.invite_codes
   where code = c and not revoked and (expires_at is null or expires_at > now())
     and (max_uses is null or uses < max_uses)
   for update;
  if cid is null then
    perform public.martiq_invite_fail('redeem', c);
    return jsonb_build_object('ok', false, 'reason', 'unknown_or_unavailable');
  end if;
  select r.email into bound_email
    from public.invite_redemptions r
   where r.code_id = cid and r.user_id is null and coalesce(r.email, '') <> ''
   order by r.redeemed_at desc limit 1;
  if bound_email is not null and lower(bound_email) <> mail then
    perform public.martiq_invite_fail('redeem', c);
    return jsonb_build_object('ok', false, 'reason', 'unknown_or_unavailable');
  end if;
  select count(*) into n from public.invite_redemptions where code_id = cid;
  if n >= 50 then
    perform public.martiq_invite_fail('redeem', c);
    return jsonb_build_object('ok', false, 'reason', 'unknown_or_unavailable');
  end if;
  update public.invite_codes set uses = uses + 1
   where id = cid and (max_uses is null or uses < max_uses);
  if not found then
    perform public.martiq_invite_fail('redeem', c);
    return jsonb_build_object('ok', false, 'reason', 'unknown_or_unavailable');
  end if;
  insert into public.invite_redemptions (code_id, email) values (cid, mail) returning claim_token into tok;
  perform public.log_admin_action('INVITE_REDEEM', null, c, jsonb_build_object('code', c, 'email', mail));
  return jsonb_build_object('ok', true, 'claim_token', tok, 'code', c, 'email', mail);
end $function$;
CREATE OR REPLACE FUNCTION public.returns_apply_stock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_old numeric; v_new numeric; v_epoch timestamptz;
begin
  if not public.stock_is_server(coalesce(new.user_id, old.user_id)) then
    return coalesce(new, old);
  end if;
  v_epoch := public.stock_epoch_for(coalesce(new.user_id, old.user_id));
  if tg_op = 'INSERT' then
    if not coalesce(new.deleted,false)
       and (v_epoch is null or new.created_at is null or new.created_at >= v_epoch) then
      perform public.stock_apply(new.user_id, new.code,
        case when new.kind = 'sale' then coalesce(new.qty,0) else -coalesce(new.qty,0) end);
    end if;
    return new;
  elsif tg_op = 'DELETE' then
    if not coalesce(old.deleted,false)
       and (v_epoch is null or old.created_at is null or old.created_at >= v_epoch) then
      perform public.stock_apply(old.user_id, old.code,
        case when old.kind = 'sale' then -coalesce(old.qty,0) else coalesce(old.qty,0) end);
    end if;
    return old;
  end if;
  if v_epoch is not null and old.created_at is not null and old.created_at < v_epoch then
    return new;
  end if;
  v_old := case when coalesce(old.deleted,false) then 0
                else (case when old.kind = 'sale' then coalesce(old.qty,0) else -coalesce(old.qty,0) end) end;
  v_new := case when coalesce(new.deleted,false) then 0
                else (case when new.kind = 'sale' then coalesce(new.qty,0) else -coalesce(new.qty,0) end) end;
  if old.code is distinct from new.code then
    perform public.stock_apply(old.user_id, old.code, -v_old);
    perform public.stock_apply(new.user_id, new.code, v_new);
  else
    perform public.stock_apply(new.user_id, new.code, v_new - v_old);
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.returns_check_sale()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare sold numeric; ret numeric; expected numeric; hi_price numeric; lo_cost numeric; hi_cost numeric;
        pname text; exp_pd numeric; v_epoch timestamptz;
begin
  if coalesce(new.deleted,false) then return new; end if;
  if new.kind is null or new.kind not in ('sale','purchase') then
    raise exception 'نوع المرتجع مش معروف، لازم يكون مردود بيع أو مردود شراء' using errcode='42501';
  end if;
  if coalesce(new.qty,0) <= 0 then
    raise exception 'الكمية لازم تكون أكبر من صفر' using errcode='42501';
  end if;
  expected := coalesce(new.qty,0) * coalesce(new.unit_price,0);
  if abs(round(coalesce(new.amount,0),2) - round(expected,2)) > 0.005 then
    raise exception 'قيمة المرتجع مش مطابقة للكمية × السعر (المتوقع %)', round(expected,2) using errcode='42501';
  end if;
  if new.created_at is not null then
    if new.created_at > now() + interval '1 day' then
      raise exception 'تاريخ المرتجع في المستقبل، راجع ساعة الجهاز' using errcode='42501';
    end if;
    if new.created_at < now() - interval '5 years' then
      raise exception 'تاريخ المرتجع أقدم من ٥ سنين، راجع التاريخ' using errcode='42501';
    end if;
  end if;
  -- the product must exist, and its name is taken from the product row, never from the request
  select p.name into pname from public.products p where p.user_id = new.user_id and p.code = new.code;
  if pname is null then
    raise exception 'الكود ده مش موجود في المخزون، مينفعش يتسجل مرتجع' using errcode='42501';
  end if;
  new.product_name := pname;
  if new.kind = 'sale' then
    select coalesce(sum(s.qty),0), coalesce(max(s.unit_price),0),
           coalesce(min(s.unit_cost),0), coalesce(max(s.unit_cost),0)
      into sold, hi_price, lo_cost, hi_cost
      from public.sales s
     where s.user_id = new.user_id and s.code = new.code and coalesce(s.deleted,false) = false;
    if sold <= 0 then
      raise exception 'مفيش بيعة مطابقة للمنتج ده، مينفعش يتسجل مرتجع' using errcode='42501';
    end if;
    if coalesce(new.unit_price,0) < 0 then
      raise exception 'سعر المرتجع لازم يكون صفر أو أكبر' using errcode='42501';
    end if;
    if coalesce(new.unit_price,0) > hi_price + 0.005 then
      raise exception 'سعر المرتجع أكبر من أعلى سعر بيع مسجل للمنتج ده (%). سجّل المرتجع بسعر البيعة', round(hi_price,2) using errcode='42501';
    end if;
    if coalesce(new.unit_cost,0) < lo_cost - 0.005 or coalesce(new.unit_cost,0) > hi_cost + 0.005 then
      raise exception 'تكلفة المرتجع مش مطابقة لتكلفة البيعة المسجلة (من % لـ %)', round(lo_cost,2), round(hi_cost,2) using errcode='42501';
    end if;
    if new.profit_delta is not null then
      exp_pd := -1 * coalesce(new.qty,0) * (coalesce(new.unit_price,0) - coalesce(new.unit_cost,0));
      if abs(round(new.profit_delta,2) - round(exp_pd,2)) > 0.005 then
        raise exception 'ربح المرتجع مش مطابق للكمية × (السعر - التكلفة) (المتوقع %)', round(exp_pd,2) using errcode='42501';
      end if;
    end if;
    select coalesce(sum(r.qty),0) into ret
      from public.returns r
     where r.user_id = new.user_id and r.code = new.code and r.kind = 'sale'
       and coalesce(r.deleted,false) = false and (new.id is null or r.id <> new.id);
    if ret + new.qty > sold then
      raise exception 'الكمية المرتجعة أكبر من المتبقي من البيعة (المتبقي %)', (sold - ret) using errcode='42501';
    end if;
  else
    if new.profit_delta is not null and abs(round(new.profit_delta,2)) > 0.005 then
      raise exception 'مردود الشراء مينفعش يكون فيه ربح' using errcode='42501';
    end if;
  end if;
  v_epoch := public.stock_epoch_for(new.user_id);
  new.stock_applied := not (
    public.stock_is_server(new.user_id)
    and v_epoch is not null
    and (new.created_at is null or new.created_at < v_epoch)
  );
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.revoke_invite(p_code text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare n int; cid uuid; uids uuid[];
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  update public.invite_codes set revoked = true
   where code = public.invite_norm(p_code) and not revoked
   returning id into cid;
  get diagnostics n = row_count;
  if cid is not null then
    select array_agg(distinct r.user_id) into uids
      from public.invite_redemptions r
     where r.code_id = cid and r.user_id is not null;
    if uids is not null then
      perform public.revoke_user_sessions(x) from unnest(uids) x;
    end if;
  end if;
  perform public.log_admin_action('INVITE_REVOKE', null, public.invite_norm(p_code),
    jsonb_build_object('code', public.invite_norm(p_code), 'changed', n > 0,
                       'sessions_revoked_for', coalesce(array_length(uids,1), 0)));
  return n > 0;
end $function$;
CREATE OR REPLACE FUNCTION public.revoke_user_sessions(target uuid)
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare n int := 0; d int := 0;
begin
  if target is null then return 0; end if;
  begin
    delete from auth.refresh_tokens where user_id = target::text; get diagnostics d = row_count; n := n + d;
  exception when others then raise log 'revoke_user_sessions refresh_tokens % : %', target, sqlerrm;
  end;
  begin
    delete from auth.sessions where user_id = target; get diagnostics d = row_count; n := n + d;
  exception when others then raise log 'revoke_user_sessions sessions % : %', target, sqlerrm;
  end;
  return n;
end $function$;
CREATE OR REPLACE FUNCTION public.sales_apply_stock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_old numeric; v_new numeric; v_epoch timestamptz;
begin
  if not public.stock_is_server(coalesce(new.user_id, old.user_id)) then
    return coalesce(new, old);
  end if;
  v_epoch := public.stock_epoch_for(coalesce(new.user_id, old.user_id));
  if tg_op = 'INSERT' then
    if not coalesce(new.deleted,false)
       and (v_epoch is null or new.created_at is null or new.created_at >= v_epoch) then
      perform public.stock_apply(new.user_id, new.code, -coalesce(new.qty,0));
    end if;
    return new;
  elsif tg_op = 'DELETE' then
    if not coalesce(old.deleted,false)
       and (v_epoch is null or old.created_at is null or old.created_at >= v_epoch) then
      perform public.stock_apply(old.user_id, old.code, coalesce(old.qty,0));
    end if;
    return old;
  end if;
  if v_epoch is not null and old.created_at is not null and old.created_at < v_epoch then
    return new;
  end if;
  v_old := case when coalesce(old.deleted,false) then 0 else coalesce(old.qty,0) end;
  v_new := case when coalesce(new.deleted,false) then 0 else coalesce(new.qty,0) end;
  if old.code is distinct from new.code then
    perform public.stock_apply(old.user_id, old.code, v_old);
    perform public.stock_apply(new.user_id, new.code, -v_new);
  else
    perform public.stock_apply(new.user_id, new.code, v_old - v_new);
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.sales_block_delete_with_returns()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_others numeric; v_returned numeric; v_new_qty numeric;
begin
  if tg_op = 'DELETE' then
    select coalesce(sum(s.qty),0) into v_others
      from public.sales s
     where s.user_id = old.user_id and s.code = old.code
       and coalesce(s.deleted,false) = false and s.id <> old.id;
    select coalesce(sum(r.qty),0) into v_returned
      from public.returns r
     where r.user_id = old.user_id and r.code = old.code and r.kind = 'sale'
       and coalesce(r.deleted,false) = false;
    if v_returned > 0 and v_others < v_returned then
      raise exception 'مينفعش تحذف بيعة ليها مرتجع، امسح المرتجع الأول' using errcode = '42501';
    end if;
    return old;
  end if;
  if coalesce(new.deleted,false) then v_new_qty := 0; else v_new_qty := coalesce(new.qty,0); end if;
  select coalesce(sum(s.qty),0) into v_others
    from public.sales s
   where s.user_id = new.user_id and s.code = new.code
     and coalesce(s.deleted,false) = false and s.id <> old.id;
  select coalesce(sum(r.qty),0) into v_returned
    from public.returns r
   where r.user_id = new.user_id and r.code = new.code and r.kind = 'sale'
     and coalesce(r.deleted,false) = false;
  if v_returned > 0 and (v_others + v_new_qty) < v_returned then
    if coalesce(new.deleted,false) and not coalesce(old.deleted,false) then
      raise exception 'مينفعش تحذف بيعة ليها مرتجع، امسح المرتجع الأول' using errcode = '42501';
    end if;
    raise exception 'التعديل ده هيخلي الكمية المرتجعة أكبر من المبيعات، عدّل الكمية أو امسح المرتجع الأول' using errcode = '42501';
  end if;
  if old.code is distinct from new.code then
    select coalesce(sum(s.qty),0) into v_others
      from public.sales s
     where s.user_id = old.user_id and s.code = old.code
       and coalesce(s.deleted,false) = false and s.id <> old.id;
    select coalesce(sum(r.qty),0) into v_returned
      from public.returns r
     where r.user_id = old.user_id and r.code = old.code and r.kind = 'sale'
       and coalesce(r.deleted,false) = false;
    if v_returned > 0 and v_others < v_returned then
      raise exception 'مينفعش تغيّر كود البيعة دي، عليها مرتجع مربوط بالكود القديم' using errcode = '42501';
    end if;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.sales_check_total()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare expected numeric; exp_profit numeric;
begin
  if coalesce(new.deleted,false) then return new; end if;
  if new.qty is null or new.unit_price is null or new.revenue is null then return new; end if;
  expected := new.qty * new.unit_price;
  if round(new.revenue, 2) <> round(expected, 2) then
    raise exception 'إجمالي البيعة مش مطابق للكمية × سعر الوحدة (المتوقع %)', round(expected, 2) using errcode='42501';
  end if;
  if new.gross_profit is not null and new.unit_cost is not null then
    exp_profit := new.qty * (new.unit_price - new.unit_cost);
    if round(new.gross_profit, 2) <> round(exp_profit, 2) then
      raise exception 'ربح البيعة مش مطابق للكمية × (السعر - التكلفة) (المتوقع %)', round(exp_profit, 2) using errcode='42501';
    end if;
  end if;
  if new.created_at is not null then
    if new.created_at > now() + interval '1 day' then
      raise exception 'تاريخ البيعة في المستقبل، راجع ساعة الجهاز' using errcode='42501';
    end if;
    if new.created_at < now() - interval '5 years' then
      raise exception 'تاريخ البيعة أقدم من ٥ سنين، راجع التاريخ' using errcode='42501';
    end if;
  end if;
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.session_is_current()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select exists (
    select 1 from auth.sessions s
     where s.id = nullif(auth.jwt() ->> 'session_id', '')::uuid
       and s.user_id = auth.uid()
  );
$function$;
CREATE OR REPLACE FUNCTION public.set_my_prefs(p_shop_name text, p_show boolean)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare uid uuid := auth.uid(); nm text;
begin
  if uid is null then raise exception 'not signed in'; end if;
  if public.is_frozen() then raise exception 'not allowed'; end if;
  if not public.access_allowed() then raise exception 'not allowed' using errcode = 'MQS03'; end if;
  nm := nullif(btrim(coalesce(p_shop_name,'')),'');
  if nm is not null and length(nm) > 200 then raise exception 'shop name too long'; end if;
  update public.profiles set shop_name = coalesce(nm, shop_name), show_shop_name = coalesce(p_show, show_shop_name) where user_id = uid;
  return true;
end $function$;
CREATE OR REPLACE FUNCTION public.sign_out_everywhere()
 RETURNS integer
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  v_uid uuid := auth.uid();
  v_n int;
begin
  if v_uid is null then raise exception 'not signed in'; end if;
  v_n := public.revoke_user_sessions(v_uid);
  perform public.log_admin_action('SIGN_OUT_ALL', v_uid, v_uid::text, jsonb_build_object('sessions_revoked', v_n));
  return v_n;
end $function$;
CREATE OR REPLACE FUNCTION public.stock_apply(p_user uuid, p_code text, p_delta numeric)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_qty numeric; v_role text;
begin
  v_role := coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb->>'role';
  if v_role in ('anon','authenticated') then
    if auth.uid() is null then raise exception 'not signed in' using errcode = 'MQS03'; end if;
    if auth.uid() <> p_user then raise exception 'not allowed' using errcode = 'MQS03'; end if;
    if not public.access_allowed() then raise exception 'not allowed' using errcode = 'MQS03'; end if;
    if public.is_frozen() then raise exception 'not allowed' using errcode = 'MQS03'; end if;
  end if;
  if p_delta is null or p_delta = 0 then return; end if;
  select s.quantity into v_qty from public.products s
   where s.user_id = p_user and s.code = p_code for update;
  if not found then
    raise exception 'الصنف «%» مش موجود في المخزون، مينفعش يتحسب', p_code using errcode = 'MQS01';
  end if;
  if coalesce(v_qty,0) + p_delta < 0 then
    raise exception 'المخزون مش كفاية: المتاح % والكمية المطلوبة %', coalesce(v_qty,0), abs(p_delta) using errcode = 'MQS01';
  end if;
  perform set_config('martiq.stock_write','1',true);
  update public.products set quantity = coalesce(v_qty,0) + p_delta where user_id = p_user and code = p_code;
  perform set_config('martiq.stock_write','0',true);
end $function$;
CREATE OR REPLACE FUNCTION public.stock_epoch_for(p_user uuid)
 RETURNS timestamp with time zone
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v timestamptz; v_role text;
begin
  v_role := coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb->>'role';
  if v_role in ('anon','authenticated') then
    if auth.uid() is null then raise exception 'not signed in' using errcode = 'MQS03'; end if;
    if auth.uid() <> p_user then raise exception 'not allowed' using errcode = 'MQS03'; end if;
  end if;
  select p.stock_epoch into v from public.profiles p where p.user_id = p_user;
  return v;
end $function$;
CREATE OR REPLACE FUNCTION public.stock_is_server(p_user uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v boolean; v_role text;
begin
  v_role := coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb->>'role';
  if v_role in ('anon','authenticated') then
    if auth.uid() is null then raise exception 'not signed in' using errcode = 'MQS03'; end if;
    if auth.uid() <> p_user then raise exception 'not allowed' using errcode = 'MQS03'; end if;
  end if;
  select coalesce(p.stock_model = 'server', false) into v from public.profiles p where p.user_id = p_user;
  return coalesce(v, false);
end $function$;
CREATE OR REPLACE FUNCTION public.stock_moves_apply_stock()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_old numeric := 0; v_new numeric := 0; v_epoch timestamptz;
begin
  if not public.stock_is_server(coalesce(new.user_id, old.user_id)) then
    return coalesce(new, old);
  end if;
  v_epoch := public.stock_epoch_for(coalesce(new.user_id, old.user_id));
  if tg_op = 'INSERT' then
    if new.kind is null then
      raise exception 'حركة المخزون وصلت من غير نوع. حدّث التطبيق لآخر نسخة عشان المخزون يتحسب صح' using errcode = 'MQS02';
    end if;
    if new.kind = 'adjust' and new.target_qty is not null then
      if v_epoch is null or new.created_at is null or new.created_at >= v_epoch then
        perform public.stock_set(new.user_id, new.code, new.target_qty);
      end if;
      return new;
    end if;
    if new.kind in ('purchase','adjust')
       and (v_epoch is null or new.created_at is null or new.created_at >= v_epoch) then
      perform public.stock_apply(new.user_id, new.code, coalesce(new.qty,0));
    end if;
    return new;
  elsif tg_op = 'DELETE' then
    if old.kind = 'adjust' and old.target_qty is not null then
      return old;  -- a set has no inverse: deleting the move leaves the quantity where it was
    end if;
    if old.kind in ('purchase','adjust')
       and (v_epoch is null or old.created_at is null or old.created_at >= v_epoch) then
      perform public.stock_apply(old.user_id, old.code, -coalesce(old.qty,0));
    end if;
    return old;
  end if;
  if new.kind = 'adjust' and new.target_qty is not null then
    perform public.stock_set(new.user_id, new.code, new.target_qty);
    return new;
  end if;
  if old.kind = 'adjust' and old.target_qty is not null then
    return new;  -- editing a set-move into a delta move does not touch the quantity
  end if;
  if coalesce(old.kind,'') not in ('purchase','adjust')
     and coalesce(new.kind,'') not in ('purchase','adjust') then
    return new;
  end if;
  if v_epoch is not null and old.created_at is not null and old.created_at < v_epoch then
    return new;
  end if;
  if coalesce(old.kind,'') in ('purchase','adjust') and not coalesce(old.deleted,false) then
    v_old := coalesce(old.qty,0);
  end if;
  if coalesce(new.kind,'') in ('purchase','adjust') and not coalesce(new.deleted,false) then
    v_new := coalesce(new.qty,0);
  end if;
  perform public.stock_apply(new.user_id, new.code, v_new - v_old);
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.stock_set(p_user uuid, p_code text, p_target numeric)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_role text; v_qty numeric;
begin
  v_role := coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb->>'role';
  if v_role in ('anon','authenticated') then
    if auth.uid() is null then raise exception 'not signed in' using errcode = 'MQS03'; end if;
    if auth.uid() <> p_user then raise exception 'not allowed' using errcode = 'MQS03'; end if;
    if not public.access_allowed() then raise exception 'not allowed' using errcode = 'MQS03'; end if;
    if public.is_frozen() then raise exception 'not allowed' using errcode = 'MQS03'; end if;
  end if;
  if p_target is null then return; end if;
  if p_target < 0 then
    raise exception 'الكمية مش ممكن تكون بالسالب: القيمة المطلوبة %', p_target using errcode = 'MQS01';
  end if;
  select s.quantity into v_qty from public.products s
   where s.user_id = p_user and s.code = p_code for update;
  if not found then
    raise exception 'الصنف «%» مش موجود في المخزون، مينفعش يتحسب', p_code using errcode = 'MQS01';
  end if;
  if coalesce(v_qty,0) = p_target then return; end if;
  perform set_config('martiq.stock_write','1',true);
  update public.products set quantity = p_target where user_id = p_user and code = p_code;
  perform set_config('martiq.stock_write','0',true);
end $function$;
CREATE OR REPLACE FUNCTION public.strip_invisible(p text)
 RETURNS text
 LANGUAGE sql
 IMMUTABLE
 SET search_path TO ''
AS $function$
  select translate(coalesce(p,''),
    chr(8203)||chr(8204)||chr(8205)||chr(65279)||
    chr(8234)||chr(8235)||chr(8236)||chr(8237)||chr(8238)||
    chr(8294)||chr(8295)||chr(8296)||chr(8297), '')
$function$;
CREATE OR REPLACE FUNCTION public.touch_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
AS $function$
begin
  new.updated_at = now();
  return new;
end $function$;
CREATE OR REPLACE FUNCTION public.unrevoke_invite(p_code text)
 RETURNS boolean
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'auth'
AS $function$
declare n int; cid uuid; uids uuid[];
begin
  if not public.is_admin() then raise exception 'not allowed'; end if;
  update public.invite_codes set revoked = false
   where code = public.invite_norm(p_code) and revoked
   returning id into cid;
  get diagnostics n = row_count;
  if cid is not null then
    select array_agg(distinct r.user_id) into uids
      from public.invite_redemptions r
     where r.code_id = cid and r.user_id is not null;
    if uids is not null then
      update auth.users set banned_until = null where id = any(uids);
    end if;
  end if;
  perform public.log_admin_action('INVITE_UNREVOKE', null, public.invite_norm(p_code),
    jsonb_build_object('code', public.invite_norm(p_code), 'changed', n > 0,
                       'unbanned_users', coalesce(array_length(uids,1), 0)));
  return n > 0;
end $function$;
CREATE OR REPLACE FUNCTION public.validate_invite(p_code text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
declare r record; c text := public.invite_norm(p_code); v_reason text;
begin
  select * into r from public.invite_codes where code = c;
  v_reason := case
    when r.id is null then 'unknown'
    when r.revoked then 'revoked'
    when r.expires_at is not null and r.expires_at <= now() then 'expired'
    when r.max_uses is not null and r.uses >= r.max_uses then 'used_up'
    else null end;
  if v_reason is null then
    return jsonb_build_object('valid', true, 'remaining', case when r.max_uses is null then null else r.max_uses - r.uses end, 'message_ar', 'الكود صحيح');
  end if;
  perform public.martiq_invite_fail('validate', c);
  return jsonb_build_object('valid', false, 'reason', v_reason,
    'message_ar', case v_reason
      when 'unknown' then 'الكود غير موجود، اتأكد من الحروف وحاول تاني'
      when 'revoked' then 'الكود ده ملغي، اطلب كود جديد من مسؤول التطبيق'
      when 'expired' then 'الكود ده انتهت صلاحيته، اطلب كود جديد من مسؤول التطبيق'
      else 'الكود ده مستخدم من قبل، كل كود لحساب واحد بس' end);
end $function$;

-- ===== FUNCTION ACLs =====
REVOKE ALL ON FUNCTION access_allowed() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION access_allowed() TO authenticated;
GRANT EXECUTE ON FUNCTION access_allowed() TO postgres;
REVOKE ALL ON FUNCTION admin_account_overview() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION admin_account_overview() TO authenticated;
GRANT EXECUTE ON FUNCTION admin_account_overview() TO postgres;
REVOKE ALL ON FUNCTION admin_delete_account(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION admin_delete_account(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION admin_delete_account(uuid) TO postgres;
REVOKE ALL ON FUNCTION admin_issue_invite(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION admin_issue_invite(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION admin_issue_invite(uuid) TO postgres;
REVOKE ALL ON FUNCTION admin_set_frozen(uuid,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION admin_set_frozen(uuid,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION admin_set_frozen(uuid,boolean) TO postgres;
REVOKE ALL ON FUNCTION admin_users_audit() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION admin_users_audit() TO postgres;
REVOKE ALL ON FUNCTION admin_users_mirror() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION admin_users_mirror() TO postgres;
REVOKE ALL ON FUNCTION audit_row_change() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION audit_row_change() TO postgres;
REVOKE ALL ON FUNCTION audit_sensitive_row() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION audit_sensitive_row() TO postgres;
REVOKE ALL ON FUNCTION claim_new_invite(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION claim_new_invite(text) TO authenticated;
GRANT EXECUTE ON FUNCTION claim_new_invite(text) TO postgres;
REVOKE ALL ON FUNCTION clean_names() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION clean_names() TO postgres;
REVOKE ALL ON FUNCTION create_invite(integer,timestamp with time zone,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION create_invite(integer,timestamp with time zone,text) TO authenticated;
GRANT EXECUTE ON FUNCTION create_invite(integer,timestamp with time zone,text) TO postgres;
REVOKE ALL ON FUNCTION delete_my_account() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION delete_my_account() TO authenticated;
GRANT EXECUTE ON FUNCTION delete_my_account() TO postgres;
REVOKE ALL ON FUNCTION enforce_session_cap() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION enforce_session_cap() TO postgres;
REVOKE ALL ON FUNCTION generate_invites(integer,timestamp with time zone,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION generate_invites(integer,timestamp with time zone,text) TO authenticated;
GRANT EXECUTE ON FUNCTION generate_invites(integer,timestamp with time zone,text) TO postgres;
REVOKE ALL ON FUNCTION handle_new_user() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION handle_new_user() TO postgres;
REVOKE ALL ON FUNCTION handle_user_confirmed() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION handle_user_confirmed() TO postgres;
REVOKE ALL ON FUNCTION invite_exempt_email(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION invite_exempt_email(text) TO postgres;
REVOKE ALL ON FUNCTION invite_gate() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION invite_gate() TO postgres;
REVOKE ALL ON FUNCTION invite_link_user() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION invite_link_user() TO postgres;
REVOKE ALL ON FUNCTION invite_norm(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION invite_norm(text) TO postgres;
REVOKE ALL ON FUNCTION invite_random_code() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION invite_random_code() TO postgres;
REVOKE ALL ON FUNCTION invite_required(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION invite_required(text) TO postgres;
REVOKE ALL ON FUNCTION is_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION is_admin() TO authenticated;
GRANT EXECUTE ON FUNCTION is_admin() TO postgres;
REVOKE ALL ON FUNCTION is_frozen() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION is_frozen() TO authenticated;
GRANT EXECUTE ON FUNCTION is_frozen() TO postgres;
REVOKE ALL ON FUNCTION list_invites() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION list_invites() TO authenticated;
GRANT EXECUTE ON FUNCTION list_invites() TO postgres;
REVOKE ALL ON FUNCTION log_admin_action(text,uuid,text,jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION log_admin_action(text,uuid,text,jsonb) TO postgres;
REVOKE ALL ON FUNCTION martiq_archive_commit(uuid,text,timestamp with time zone,text,integer,text,jsonb,jsonb,integer,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_archive_commit(uuid,text,timestamp with time zone,text,integer,text,jsonb,jsonb,integer,uuid) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_archive_commit(uuid,text,timestamp with time zone,text,integer,text,jsonb,jsonb,integer,uuid) TO service_role;
REVOKE ALL ON FUNCTION martiq_archive_export(uuid,text,timestamp with time zone) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_archive_export(uuid,text,timestamp with time zone) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_archive_export(uuid,text,timestamp with time zone) TO service_role;
REVOKE ALL ON FUNCTION martiq_archive_period_bounds(text,timestamp with time zone) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_archive_period_bounds(text,timestamp with time zone) TO postgres;
REVOKE ALL ON FUNCTION martiq_archive_plan(timestamp with time zone,uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_archive_plan(timestamp with time zone,uuid) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_archive_plan(timestamp with time zone,uuid) TO service_role;
REVOKE ALL ON FUNCTION martiq_archive_rowcounts(uuid,text,timestamp with time zone) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_archive_rowcounts(uuid,text,timestamp with time zone) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_archive_rowcounts(uuid,text,timestamp with time zone) TO service_role;
REVOKE ALL ON FUNCTION martiq_archive_sale_archivable(sales,timestamp with time zone) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_archive_sale_archivable(sales,timestamp with time zone) TO postgres;
REVOKE ALL ON FUNCTION martiq_archive_trigger(boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_archive_trigger(boolean) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_archive_trigger(boolean) TO service_role;
REVOKE ALL ON FUNCTION martiq_auth_send_admit(text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_auth_send_admit(text,text,text) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_auth_send_admit(text,text,text) TO service_role;
REVOKE ALL ON FUNCTION martiq_claim_stock(jsonb) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_claim_stock(jsonb) TO authenticated;
GRANT EXECUTE ON FUNCTION martiq_claim_stock(jsonb) TO postgres;
REVOKE ALL ON FUNCTION martiq_enable_server_stock() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_enable_server_stock() TO authenticated;
GRANT EXECUTE ON FUNCTION martiq_enable_server_stock() TO postgres;
REVOKE ALL ON FUNCTION martiq_invite_admit_code(text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_invite_admit_code(text,text,text) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_invite_admit_code(text,text,text) TO service_role;
REVOKE ALL ON FUNCTION martiq_invite_fail(text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_invite_fail(text,text,text) TO postgres;
REVOKE ALL ON FUNCTION martiq_login_finish(uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_login_finish(uuid,text) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_login_finish(uuid,text) TO service_role;
REVOKE ALL ON FUNCTION martiq_login_ip_key(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_login_ip_key(text) TO postgres;
REVOKE ALL ON FUNCTION martiq_login_reserve(text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_login_reserve(text,text) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_login_reserve(text,text) TO service_role;
REVOKE ALL ON FUNCTION martiq_purge_old_data(boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_purge_old_data(boolean) TO postgres;
REVOKE ALL ON FUNCTION martiq_signup_precheck(text,text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_signup_precheck(text,text,text) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_signup_precheck(text,text,text) TO service_role;
REVOKE ALL ON FUNCTION martiq_signup_rollback(uuid,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION martiq_signup_rollback(uuid,text) TO postgres;
GRANT EXECUTE ON FUNCTION martiq_signup_rollback(uuid,text) TO service_role;
REVOKE ALL ON FUNCTION my_invite_status() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION my_invite_status() TO authenticated;
GRANT EXECUTE ON FUNCTION my_invite_status() TO postgres;
REVOKE ALL ON FUNCTION products_check_shop() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION products_check_shop() TO postgres;
REVOKE ALL ON FUNCTION products_guard_quantity() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION products_guard_quantity() TO postgres;
REVOKE ALL ON FUNCTION products_set_actor() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION products_set_actor() TO postgres;
REVOKE ALL ON FUNCTION profiles_delete_my_data() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION profiles_delete_my_data() TO authenticated;
GRANT EXECUTE ON FUNCTION profiles_delete_my_data() TO postgres;
REVOKE ALL ON FUNCTION profiles_guard_flags() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION profiles_guard_flags() TO postgres;
REVOKE ALL ON FUNCTION redeem_invite(text,text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION redeem_invite(text,text) TO anon;
GRANT EXECUTE ON FUNCTION redeem_invite(text,text) TO authenticated;
GRANT EXECUTE ON FUNCTION redeem_invite(text,text) TO postgres;
REVOKE ALL ON FUNCTION returns_apply_stock() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION returns_apply_stock() TO postgres;
REVOKE ALL ON FUNCTION returns_check_sale() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION returns_check_sale() TO postgres;
REVOKE ALL ON FUNCTION revoke_invite(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION revoke_invite(text) TO authenticated;
GRANT EXECUTE ON FUNCTION revoke_invite(text) TO postgres;
REVOKE ALL ON FUNCTION revoke_user_sessions(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION revoke_user_sessions(uuid) TO postgres;
REVOKE ALL ON FUNCTION sales_apply_stock() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION sales_apply_stock() TO postgres;
REVOKE ALL ON FUNCTION sales_block_delete_with_returns() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION sales_block_delete_with_returns() TO postgres;
REVOKE ALL ON FUNCTION sales_check_total() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION sales_check_total() TO postgres;
REVOKE ALL ON FUNCTION session_is_current() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION session_is_current() TO authenticated;
GRANT EXECUTE ON FUNCTION session_is_current() TO postgres;
REVOKE ALL ON FUNCTION set_my_prefs(text,boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION set_my_prefs(text,boolean) TO authenticated;
GRANT EXECUTE ON FUNCTION set_my_prefs(text,boolean) TO postgres;
REVOKE ALL ON FUNCTION sign_out_everywhere() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION sign_out_everywhere() TO authenticated;
GRANT EXECUTE ON FUNCTION sign_out_everywhere() TO postgres;
REVOKE ALL ON FUNCTION stock_apply(uuid,text,numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION stock_apply(uuid,text,numeric) TO postgres;
GRANT EXECUTE ON FUNCTION stock_apply(uuid,text,numeric) TO service_role;
REVOKE ALL ON FUNCTION stock_epoch_for(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION stock_epoch_for(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION stock_epoch_for(uuid) TO postgres;
GRANT EXECUTE ON FUNCTION stock_epoch_for(uuid) TO service_role;
REVOKE ALL ON FUNCTION stock_is_server(uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION stock_is_server(uuid) TO authenticated;
GRANT EXECUTE ON FUNCTION stock_is_server(uuid) TO postgres;
GRANT EXECUTE ON FUNCTION stock_is_server(uuid) TO service_role;
REVOKE ALL ON FUNCTION stock_moves_apply_stock() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION stock_moves_apply_stock() TO postgres;
REVOKE ALL ON FUNCTION stock_set(uuid,text,numeric) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION stock_set(uuid,text,numeric) TO postgres;
REVOKE ALL ON FUNCTION strip_invisible(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION strip_invisible(text) TO postgres;
REVOKE ALL ON FUNCTION touch_updated_at() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION touch_updated_at() TO postgres;
REVOKE ALL ON FUNCTION unrevoke_invite(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION unrevoke_invite(text) TO authenticated;
GRANT EXECUTE ON FUNCTION unrevoke_invite(text) TO postgres;
REVOKE ALL ON FUNCTION validate_invite(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION validate_invite(text) TO anon;
GRANT EXECUTE ON FUNCTION validate_invite(text) TO authenticated;
GRANT EXECUTE ON FUNCTION validate_invite(text) TO postgres;

-- ===== TRIGGERS (40) =====
CREATE TRIGGER admin_users_audit_trg AFTER INSERT OR DELETE OR UPDATE ON public.admin_users FOR EACH ROW EXECUTE FUNCTION admin_users_audit();
CREATE TRIGGER admin_users_mirror_trg AFTER INSERT OR DELETE OR UPDATE ON public.admin_users FOR EACH ROW EXECUTE FUNCTION admin_users_mirror();
CREATE TRIGGER audit_customers AFTER INSERT OR DELETE OR UPDATE ON public.customers FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER audit_expenses AFTER INSERT OR DELETE OR UPDATE ON public.expenses FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER audit_invite_codes AFTER INSERT OR DELETE OR UPDATE ON public.invite_codes FOR EACH ROW EXECUTE FUNCTION audit_sensitive_row();
CREATE TRIGGER audit_invite_redemptions AFTER INSERT OR DELETE OR UPDATE ON public.invite_redemptions FOR EACH ROW EXECUTE FUNCTION audit_sensitive_row();
CREATE TRIGGER audit_products AFTER INSERT OR DELETE OR UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER audit_profiles AFTER INSERT OR DELETE OR UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION audit_sensitive_row();
CREATE TRIGGER audit_returns AFTER INSERT OR DELETE OR UPDATE ON public.returns FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER audit_sales AFTER INSERT OR DELETE OR UPDATE ON public.sales FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER audit_shops AFTER INSERT OR DELETE OR UPDATE ON public.shops FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER audit_source_products AFTER INSERT OR DELETE OR UPDATE ON public.source_products FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER audit_stock_moves AFTER INSERT OR DELETE OR UPDATE ON public.stock_moves FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER audit_suppliers AFTER INSERT OR DELETE OR UPDATE ON public.suppliers FOR EACH ROW EXECUTE FUNCTION audit_row_change();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.customers FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.expenses FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.returns FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.sales FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.shops FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.source_products FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER clean_names_trg BEFORE INSERT OR UPDATE ON public.suppliers FOR EACH ROW EXECUTE FUNCTION clean_names();
CREATE TRIGGER products_actor_trg BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION products_set_actor();
CREATE TRIGGER products_check_shop_trg BEFORE INSERT OR UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION products_check_shop();
CREATE TRIGGER products_guard_quantity_trg BEFORE INSERT OR UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION products_guard_quantity();
CREATE TRIGGER profiles_guard_flags_trg BEFORE INSERT OR UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION profiles_guard_flags();
CREATE TRIGGER returns_apply_stock_trg AFTER INSERT OR DELETE OR UPDATE ON public.returns FOR EACH ROW EXECUTE FUNCTION returns_apply_stock();
CREATE TRIGGER returns_check_sale_trg BEFORE INSERT OR UPDATE ON public.returns FOR EACH ROW EXECUTE FUNCTION returns_check_sale();
CREATE TRIGGER sales_apply_stock_trg AFTER INSERT OR DELETE OR UPDATE ON public.sales FOR EACH ROW EXECUTE FUNCTION sales_apply_stock();
CREATE TRIGGER sales_block_delete BEFORE DELETE ON public.sales FOR EACH ROW EXECUTE FUNCTION sales_block_delete_with_returns();
CREATE TRIGGER sales_block_soft_delete BEFORE UPDATE ON public.sales FOR EACH ROW EXECUTE FUNCTION sales_block_delete_with_returns();
CREATE TRIGGER sales_check_total_trg BEFORE INSERT OR UPDATE ON public.sales FOR EACH ROW EXECUTE FUNCTION sales_check_total();
CREATE TRIGGER stock_moves_apply_stock_trg AFTER INSERT OR DELETE OR UPDATE ON public.stock_moves FOR EACH ROW EXECUTE FUNCTION stock_moves_apply_stock();
CREATE TRIGGER touch_expenses BEFORE UPDATE ON public.expenses FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER touch_products BEFORE UPDATE ON public.products FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER touch_sales BEFORE UPDATE ON public.sales FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER touch_shops BEFORE UPDATE ON public.shops FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER touch_source_products BEFORE UPDATE ON public.source_products FOR EACH ROW EXECUTE FUNCTION touch_updated_at();
CREATE TRIGGER touch_stock_moves BEFORE UPDATE ON public.stock_moves FOR EACH ROW EXECUTE FUNCTION touch_updated_at();

-- ===== TABLE GRANTS (134) =====
GRANT DELETE ON TABLE public.archive_batches TO service_role;
GRANT DELETE ON TABLE public.archive_runs TO service_role;
GRANT DELETE ON TABLE public.customers TO authenticated;
GRANT DELETE ON TABLE public.expenses TO authenticated;
GRANT DELETE ON TABLE public.login_attempts TO service_role;
GRANT DELETE ON TABLE public.login_ip_attempts TO service_role;
GRANT DELETE ON TABLE public.login_ip_throttle TO service_role;
GRANT DELETE ON TABLE public.login_throttle TO service_role;
GRANT DELETE ON TABLE public.notifications TO authenticated;
GRANT DELETE ON TABLE public.products TO authenticated;
GRANT DELETE ON TABLE public.returns TO authenticated;
GRANT DELETE ON TABLE public.sales TO authenticated;
GRANT DELETE ON TABLE public.shops TO authenticated;
GRANT DELETE ON TABLE public.source_products TO authenticated;
GRANT DELETE ON TABLE public.stock_moves TO authenticated;
GRANT DELETE ON TABLE public.suppliers TO authenticated;
GRANT INSERT ON TABLE public.archive_batches TO service_role;
GRANT INSERT ON TABLE public.archive_runs TO service_role;
GRANT INSERT ON TABLE public.customers TO authenticated;
GRANT INSERT ON TABLE public.expenses TO authenticated;
GRANT INSERT ON TABLE public.login_attempts TO service_role;
GRANT INSERT ON TABLE public.login_ip_attempts TO service_role;
GRANT INSERT ON TABLE public.login_ip_throttle TO service_role;
GRANT INSERT ON TABLE public.login_throttle TO service_role;
GRANT INSERT ON TABLE public.notifications TO authenticated;
GRANT INSERT ON TABLE public.products TO authenticated;
GRANT INSERT ON TABLE public.returns TO authenticated;
GRANT INSERT ON TABLE public.sales TO authenticated;
GRANT INSERT ON TABLE public.shops TO authenticated;
GRANT INSERT ON TABLE public.source_products TO authenticated;
GRANT INSERT ON TABLE public.stock_moves TO authenticated;
GRANT INSERT ON TABLE public.suppliers TO authenticated;
GRANT REFERENCES ON TABLE public.admin_users TO service_role;
GRANT REFERENCES ON TABLE public.archive_batches TO service_role;
GRANT REFERENCES ON TABLE public.archive_runs TO service_role;
GRANT REFERENCES ON TABLE public.audit_log TO service_role;
GRANT REFERENCES ON TABLE public.customers TO service_role;
GRANT REFERENCES ON TABLE public.deleted_accounts TO service_role;
GRANT REFERENCES ON TABLE public.expenses TO service_role;
GRANT REFERENCES ON TABLE public.invite_claim_attempts TO service_role;
GRANT REFERENCES ON TABLE public.invite_codes TO service_role;
GRANT REFERENCES ON TABLE public.invite_exempt_emails TO service_role;
GRANT REFERENCES ON TABLE public.invite_redemptions TO service_role;
GRANT REFERENCES ON TABLE public.login_ip_attempts TO service_role;
GRANT REFERENCES ON TABLE public.login_ip_throttle TO service_role;
GRANT REFERENCES ON TABLE public.login_throttle TO service_role;
GRANT REFERENCES ON TABLE public.notifications TO service_role;
GRANT REFERENCES ON TABLE public.products TO service_role;
GRANT REFERENCES ON TABLE public.profiles TO service_role;
GRANT REFERENCES ON TABLE public.returns TO service_role;
GRANT REFERENCES ON TABLE public.sales TO service_role;
GRANT REFERENCES ON TABLE public.shops TO service_role;
GRANT REFERENCES ON TABLE public.source_products TO service_role;
GRANT REFERENCES ON TABLE public.stock_moves TO service_role;
GRANT REFERENCES ON TABLE public.suppliers TO service_role;
GRANT SELECT ON TABLE public.archive_batches TO service_role;
GRANT SELECT ON TABLE public.archive_runs TO service_role;
GRANT SELECT ON TABLE public.audit_log TO authenticated;
GRANT SELECT ON TABLE public.customers TO authenticated;
GRANT SELECT ON TABLE public.deleted_accounts TO authenticated;
GRANT SELECT ON TABLE public.expenses TO authenticated;
GRANT SELECT ON TABLE public.login_attempts TO service_role;
GRANT SELECT ON TABLE public.login_ip_attempts TO service_role;
GRANT SELECT ON TABLE public.login_ip_throttle TO service_role;
GRANT SELECT ON TABLE public.login_throttle TO service_role;
GRANT SELECT ON TABLE public.notifications TO authenticated;
GRANT SELECT ON TABLE public.products TO authenticated;
GRANT SELECT ON TABLE public.profiles TO authenticated;
GRANT SELECT ON TABLE public.returns TO authenticated;
GRANT SELECT ON TABLE public.sales TO authenticated;
GRANT SELECT ON TABLE public.shops TO authenticated;
GRANT SELECT ON TABLE public.source_products TO authenticated;
GRANT SELECT ON TABLE public.stock_moves TO authenticated;
GRANT SELECT ON TABLE public.suppliers TO authenticated;
GRANT TRIGGER ON TABLE public.admin_users TO service_role;
GRANT TRIGGER ON TABLE public.archive_batches TO service_role;
GRANT TRIGGER ON TABLE public.archive_runs TO service_role;
GRANT TRIGGER ON TABLE public.audit_log TO service_role;
GRANT TRIGGER ON TABLE public.customers TO service_role;
GRANT TRIGGER ON TABLE public.deleted_accounts TO service_role;
GRANT TRIGGER ON TABLE public.expenses TO service_role;
GRANT TRIGGER ON TABLE public.invite_claim_attempts TO service_role;
GRANT TRIGGER ON TABLE public.invite_codes TO service_role;
GRANT TRIGGER ON TABLE public.invite_exempt_emails TO service_role;
GRANT TRIGGER ON TABLE public.invite_redemptions TO service_role;
GRANT TRIGGER ON TABLE public.login_ip_attempts TO service_role;
GRANT TRIGGER ON TABLE public.login_ip_throttle TO service_role;
GRANT TRIGGER ON TABLE public.login_throttle TO service_role;
GRANT TRIGGER ON TABLE public.notifications TO service_role;
GRANT TRIGGER ON TABLE public.products TO service_role;
GRANT TRIGGER ON TABLE public.profiles TO service_role;
GRANT TRIGGER ON TABLE public.returns TO service_role;
GRANT TRIGGER ON TABLE public.sales TO service_role;
GRANT TRIGGER ON TABLE public.shops TO service_role;
GRANT TRIGGER ON TABLE public.source_products TO service_role;
GRANT TRIGGER ON TABLE public.stock_moves TO service_role;
GRANT TRIGGER ON TABLE public.suppliers TO service_role;
GRANT TRUNCATE ON TABLE public.admin_users TO service_role;
GRANT TRUNCATE ON TABLE public.archive_batches TO service_role;
GRANT TRUNCATE ON TABLE public.archive_runs TO service_role;
GRANT TRUNCATE ON TABLE public.audit_log TO service_role;
GRANT TRUNCATE ON TABLE public.customers TO service_role;
GRANT TRUNCATE ON TABLE public.deleted_accounts TO service_role;
GRANT TRUNCATE ON TABLE public.expenses TO service_role;
GRANT TRUNCATE ON TABLE public.invite_claim_attempts TO service_role;
GRANT TRUNCATE ON TABLE public.invite_codes TO service_role;
GRANT TRUNCATE ON TABLE public.invite_exempt_emails TO service_role;
GRANT TRUNCATE ON TABLE public.invite_redemptions TO service_role;
GRANT TRUNCATE ON TABLE public.login_ip_attempts TO service_role;
GRANT TRUNCATE ON TABLE public.login_ip_throttle TO service_role;
GRANT TRUNCATE ON TABLE public.login_throttle TO service_role;
GRANT TRUNCATE ON TABLE public.notifications TO service_role;
GRANT TRUNCATE ON TABLE public.products TO service_role;
GRANT TRUNCATE ON TABLE public.profiles TO service_role;
GRANT TRUNCATE ON TABLE public.returns TO service_role;
GRANT TRUNCATE ON TABLE public.sales TO service_role;
GRANT TRUNCATE ON TABLE public.shops TO service_role;
GRANT TRUNCATE ON TABLE public.source_products TO service_role;
GRANT TRUNCATE ON TABLE public.stock_moves TO service_role;
GRANT TRUNCATE ON TABLE public.suppliers TO service_role;
GRANT UPDATE ON TABLE public.archive_batches TO service_role;
GRANT UPDATE ON TABLE public.archive_runs TO service_role;
GRANT UPDATE ON TABLE public.customers TO authenticated;
GRANT UPDATE ON TABLE public.expenses TO authenticated;
GRANT UPDATE ON TABLE public.login_ip_throttle TO service_role;
GRANT UPDATE ON TABLE public.login_throttle TO service_role;
GRANT UPDATE ON TABLE public.notifications TO authenticated;
GRANT UPDATE ON TABLE public.products TO authenticated;
GRANT UPDATE ON TABLE public.returns TO authenticated;
GRANT UPDATE ON TABLE public.sales TO authenticated;
GRANT UPDATE ON TABLE public.shops TO authenticated;
GRANT UPDATE ON TABLE public.source_products TO authenticated;
GRANT UPDATE ON TABLE public.stock_moves TO authenticated;
GRANT UPDATE ON TABLE public.suppliers TO authenticated;

-- ===== CRON JOBS (2) =====
SELECT cron.schedule('martiq-purge-old-data', '0 2 * * *', $job$select public.martiq_purge_old_data(false)$job$);
SELECT cron.schedule('martiq-archive-daily', '15 2 * * *', $job$select public.martiq_archive_trigger(false)$job$);

-- ===== STORAGE BUCKETS (config, not schema) (1) =====
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types) values ('martiq-archive','martiq-archive',false,52428800,null) on conflict (id) do nothing;
-- VIEWS: (none)
