-- Migration: Add QR validation, delivery verification, device tokens, and payment fields

-- 1. Ensure type public.user_role has 'delivery_agent'
alter type public.user_role add value if not exists 'delivery_agent';

-- 2. Create delivery verification tokens table
create table if not exists public.delivery_verification_tokens (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete cascade,
  token text not null unique,
  expires_at timestamptz not null,
  verified_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint delivery_verification_tokens_token_not_blank check (length(btrim(token)) > 0)
);

-- 3. Create user device tokens table (for FCM push notifications)
create table if not exists public.user_device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.users(id) on delete cascade,
  fcm_token text not null unique,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint user_device_tokens_fcm_token_not_blank check (length(btrim(fcm_token)) > 0)
);

-- 4. Add payment tracking columns to orders table
alter table public.orders 
  add column if not exists payment_status text default 'pending' 
  constraint orders_payment_status_check check (payment_status in ('pending', 'paid', 'failed')),
  add column if not exists payment_reference text unique,
  add column if not exists payment_method text;

-- 5. Enable Row Level Security (RLS) on new tables
alter table public.delivery_verification_tokens enable row level security;
alter table public.user_device_tokens enable row level security;

-- 6. RLS Policies
create policy "Authenticated users can read delivery tokens"
  on public.delivery_verification_tokens for select
  to authenticated
  using (true);

create policy "Owners and admins can manage delivery tokens"
  on public.delivery_verification_tokens for all
  to authenticated
  using (
    exists (
      select 1 from public.orders o
      where o.id = delivery_verification_tokens.order_id
        and (public.owns_restaurant(o.restaurant_id) or public.is_admin())
    )
  );

create policy "Users can manage their own device tokens"
  on public.user_device_tokens for all
  to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- 7. Add set_updated_at triggers to new tables
create trigger set_delivery_verification_tokens_updated_at
  before update on public.delivery_verification_tokens
  for each row execute function public.set_updated_at();

create trigger set_user_device_tokens_updated_at
  before update on public.user_device_tokens
  for each row execute function public.set_updated_at();

-- 8. Create unified Token Validation RPC function
create or replace function public.validate_qr_token(token_text text)
returns json
language plpgsql
security definer
set search_path = public
as $$
declare
  t_id uuid;
  r_id uuid;
  t_label text;
  e_at timestamptz;
  r_at timestamptz;
  o_id uuid;
  v_at timestamptz;
begin
  -- 1. Check restaurant table QR tokens
  select id, restaurant_id, table_label, expires_at, revoked_at
  into t_id, r_id, t_label, e_at, r_at
  from public.qr_tokens
  where token = token_text;

  if t_id is not null then
    if r_at is not null then
      return json_build_object('valid', false, 'error', 'Token has been revoked');
    end if;
    if e_at is not null and e_at < now() then
      return json_build_object('valid', false, 'error', 'Token has expired');
    end if;
    return json_build_object(
      'valid', true,
      'type', 'table',
      'token_id', t_id,
      'restaurant_id', r_id,
      'table_label', t_label
    );
  end if;

  -- 2. Check delivery verification tokens
  select id, order_id, expires_at, verified_at
  into t_id, o_id, e_at, v_at
  from public.delivery_verification_tokens
  where token = token_text;

  if t_id is not null then
    if v_at is not null then
      return json_build_object('valid', false, 'error', 'Token already used');
    end if;
    if e_at < now() then
      return json_build_object('valid', false, 'error', 'Token has expired');
    end if;

    -- Mark token as verified to prevent token reuse
    update public.delivery_verification_tokens
    set verified_at = now()
    where id = t_id;

    -- Update corresponding order status to completed
    update public.orders
    set status = 'completed',
        updated_at = now()
    where id = o_id;

    return json_build_object(
      'valid', true,
      'type', 'delivery',
      'token_id', t_id,
      'order_id', o_id
    );
  end if;

  return json_build_object('valid', false, 'error', 'Invalid token');
end;
$$;
