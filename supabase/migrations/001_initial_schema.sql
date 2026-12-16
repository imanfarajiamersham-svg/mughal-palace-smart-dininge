-- Mughal Palace Smart Dining: initial PostgreSQL schema
create extension if not exists vector;
-- Apply only in a new Supabase project after reviewing with the developer.
create extension if not exists pgcrypto;

create type public.staff_role as enum ('owner','manager','staff');
create type public.voucher_status as enum ('available','redeemed','expired','cancelled');
create type public.loyalty_tx_type as enum ('earn','reward_issued','redeem','adjustment','reversal');

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  email text,
  phone text,
  email_verified_at timestamptz,
  phone_verified_at timestamptz,
  status text not null default 'active' check (status in ('active','suspended','deleted')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (email is not null or phone is not null)
);
create unique index profiles_email_unique on public.profiles(lower(email)) where email is not null;
create unique index profiles_phone_unique on public.profiles(phone) where phone is not null;

create table public.customer_preferences (
  customer_id uuid primary key references public.profiles(id) on delete cascade,
  preferred_contact_method text check (preferred_contact_method in ('email','sms')),
  email_marketing_consent boolean not null default false,
  sms_marketing_consent boolean not null default false,
  consent_updated_at timestamptz
);

create table public.staff_users (
  id uuid primary key default gen_random_uuid(),
  auth_user_id uuid not null unique references auth.users(id) on delete cascade,
  role public.staff_role not null default 'staff',
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.menu_categories (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  slug text not null unique,
  description text,
  display_order integer not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table public.menu_items (
  id uuid primary key default gen_random_uuid(),
  category_id uuid references public.menu_categories(id) on delete set null,
  name text not null,
  slug text not null unique,
  description text,
  price_pence integer not null check (price_pence >= 0),
  image_path text,
  spice_level text,
  is_vegetarian boolean not null default false,
  is_vegan boolean not null default false,
  is_available boolean not null default true,
  is_featured boolean not null default false,
  qualifies_for_loyalty boolean not null default false,
  qualifies_for_reward boolean not null default false,
  approved_for_ai boolean not null default false,
  approved_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table public.menu_item_allergens (
  id uuid primary key default gen_random_uuid(),
  menu_item_id uuid not null references public.menu_items(id) on delete cascade,
  allergen_code text not null,
  allergen_name text not null,
  verified_by uuid references public.staff_users(id),
  verified_at timestamptz,
  unique(menu_item_id, allergen_code)
);

create table public.ai_knowledge (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  content text not null,
  source_type text not null default 'menu',
  menu_item_id uuid references public.menu_items(id) on delete cascade,
  is_approved boolean not null default false,
  embedding vector(1536),
  updated_at timestamptz not null default now()
);

create table public.ai_conversations (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  expires_at timestamptz
);
create table public.ai_messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.ai_conversations(id) on delete cascade,
  role text not null check (role in ('user','assistant')),
  message text not null,
  created_at timestamptz not null default now()
);

create table public.loyalty_rules (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Buy 9 qualifying main courses, get the 10th free',
  stamps_required integer not null default 9 check (stamps_required > 0),
  reward_type text not null default 'free_qualifying_main',
  reward_max_value_pence integer not null check (reward_max_value_pence >= 0),
  voucher_expiry_days integer not null default 90 check (voucher_expiry_days > 0),
  is_active boolean not null default false,
  effective_from timestamptz not null default now(),
  created_at timestamptz not null default now()
);
create table public.loyalty_accounts (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null unique references public.profiles(id) on delete cascade,
  current_stamps integer not null default 0 check (current_stamps between 0 and 8),
  lifetime_stamps integer not null default 0 check (lifetime_stamps >= 0),
  status text not null default 'active' check (status in ('active','suspended')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table public.purchase_verifications (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id),
  staff_user_id uuid not null references public.staff_users(id),
  receipt_reference text not null,
  transaction_reference text not null,
  qualifying_quantity integer not null check (qualifying_quantity > 0),
  status text not null default 'verified' check (status in ('pending','verified','rejected','reversed')),
  verified_at timestamptz not null default now(),
  unique(transaction_reference)
);
create table public.loyalty_transactions (
  id uuid primary key default gen_random_uuid(),
  loyalty_account_id uuid not null references public.loyalty_accounts(id),
  transaction_type public.loyalty_tx_type not null,
  stamps_change integer not null,
  purchase_verification_id uuid references public.purchase_verifications(id),
  voucher_id uuid,
  staff_user_id uuid references public.staff_users(id),
  description text,
  created_at timestamptz not null default now()
);
create table public.vouchers (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id),
  loyalty_account_id uuid not null references public.loyalty_accounts(id),
  voucher_code text not null unique,
  status public.voucher_status not null default 'available',
  reward_type text not null default 'free_qualifying_main',
  maximum_value_pence integer not null check (maximum_value_pence >= 0),
  issued_at timestamptz not null default now(),
  expires_at timestamptz not null,
  redeemed_at timestamptz,
  redeemed_by uuid references public.staff_users(id)
);
alter table public.loyalty_transactions add constraint loyalty_tx_voucher_fk foreign key (voucher_id) references public.vouchers(id);
create table public.voucher_redemptions (
  id uuid primary key default gen_random_uuid(),
  voucher_id uuid not null unique references public.vouchers(id),
  staff_user_id uuid not null references public.staff_users(id),
  transaction_reference text not null unique,
  redeemed_at timestamptz not null default now()
);
create table public.restaurant_tables (
  id uuid primary key default gen_random_uuid(),
  table_number text not null unique,
  qr_token text not null unique default encode(gen_random_bytes(24),'hex'),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  staff_user_id uuid references public.staff_users(id),
  action text not null,
  entity_type text not null,
  entity_id uuid,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

-- RLS: enable on all application tables. Add narrowly scoped policies after auth flows are implemented.
alter table public.profiles enable row level security;
alter table public.customer_preferences enable row level security;
alter table public.staff_users enable row level security;
alter table public.menu_categories enable row level security;
alter table public.menu_items enable row level security;
alter table public.menu_item_allergens enable row level security;
alter table public.ai_knowledge enable row level security;
alter table public.ai_conversations enable row level security;
alter table public.ai_messages enable row level security;
alter table public.loyalty_rules enable row level security;
alter table public.loyalty_accounts enable row level security;
alter table public.purchase_verifications enable row level security;
alter table public.loyalty_transactions enable row level security;
alter table public.vouchers enable row level security;
alter table public.voucher_redemptions enable row level security;
alter table public.restaurant_tables enable row level security;
alter table public.audit_logs enable row level security;

-- Public read-only access to active menu records. No public write policies are created.
create policy "Public can read active categories" on public.menu_categories for select using (is_active = true);
create policy "Public can read available menu items" on public.menu_items for select using (is_available = true);
create policy "Public can read allergens for available dishes" on public.menu_item_allergens for select using (exists (select 1 from public.menu_items m where m.id = menu_item_id and m.is_available = true));

-- IMPORTANT: customer/staff write policies and SECURITY DEFINER transaction functions must be added
-- and tested before any live use. Never expose the service-role key in the browser.
