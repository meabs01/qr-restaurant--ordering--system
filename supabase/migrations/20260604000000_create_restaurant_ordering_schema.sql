begin;

create extension if not exists pgcrypto;

create type public.user_role as enum ('customer', 'restaurant_owner', 'staff', 'admin');
create type public.order_status as enum ('pending', 'confirmed', 'preparing', 'ready', 'served', 'completed', 'cancelled');
create type public.order_item_status as enum ('pending', 'preparing', 'ready', 'served', 'cancelled');

create table public.users (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  full_name text,
  phone text,
  role public.user_role not null default 'customer',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.restaurants (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.users(id) on delete restrict,
  name text not null,
  slug text not null unique,
  description text,
  address text,
  phone text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint restaurants_slug_format check (slug ~ '^[a-z0-9]+(?:-[a-z0-9]+)*$')
);

create table public.menu_items (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  name text not null,
  description text,
  price numeric(12, 2) not null,
  currency char(3) not null default 'USD',
  image_url text,
  category text,
  is_available boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint menu_items_price_non_negative check (price >= 0),
  constraint menu_items_currency_uppercase check (currency = upper(currency)),
  constraint menu_items_id_restaurant_id_unique unique (id, restaurant_id)
);

create table public.qr_tokens (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete cascade,
  token text not null unique,
  table_label text not null,
  expires_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint qr_tokens_token_not_blank check (length(btrim(token)) > 0),
  constraint qr_tokens_table_label_not_blank check (length(btrim(table_label)) > 0),
  constraint qr_tokens_id_restaurant_id_unique unique (id, restaurant_id)
);

create table public.orders (
  id uuid primary key default gen_random_uuid(),
  restaurant_id uuid not null references public.restaurants(id) on delete restrict,
  customer_id uuid references public.users(id) on delete set null,
  qr_token_id uuid,
  table_label text,
  status public.order_status not null default 'pending',
  subtotal numeric(12, 2) not null default 0,
  tax numeric(12, 2) not null default 0,
  service_charge numeric(12, 2) not null default 0,
  total numeric(12, 2) not null default 0,
  currency char(3) not null default 'USD',
  notes text,
  placed_at timestamptz not null default now(),
  completed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint orders_amounts_non_negative check (
    subtotal >= 0 and tax >= 0 and service_charge >= 0 and total >= 0
  ),
  constraint orders_currency_uppercase check (currency = upper(currency)),
  constraint orders_completed_at_required check (
    (status = 'completed' and completed_at is not null)
    or (status <> 'completed')
  ),
  constraint orders_id_restaurant_id_unique unique (id, restaurant_id),
  constraint orders_qr_token_restaurant_fk
    foreign key (qr_token_id, restaurant_id)
    references public.qr_tokens(id, restaurant_id)
    on delete set null (qr_token_id)
    deferrable initially immediate
);

create table public.order_items (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null,
  menu_item_id uuid,
  restaurant_id uuid not null references public.restaurants(id) on delete restrict,
  name_snapshot text not null,
  unit_price numeric(12, 2) not null,
  quantity integer not null,
  line_total numeric(12, 2) generated always as (unit_price * quantity) stored,
  status public.order_item_status not null default 'pending',
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint order_items_unit_price_non_negative check (unit_price >= 0),
  constraint order_items_quantity_positive check (quantity > 0),
  constraint order_items_order_restaurant_fk
    foreign key (order_id, restaurant_id)
    references public.orders(id, restaurant_id)
    on delete cascade
    deferrable initially immediate,
  constraint order_items_menu_item_restaurant_fk
    foreign key (menu_item_id, restaurant_id)
    references public.menu_items(id, restaurant_id)
    on delete set null (menu_item_id)
    deferrable initially immediate
);

create index restaurants_owner_id_idx on public.restaurants(owner_id);
create index menu_items_restaurant_id_idx on public.menu_items(restaurant_id);
create index menu_items_available_idx on public.menu_items(restaurant_id, is_available);
create index qr_tokens_restaurant_id_idx on public.qr_tokens(restaurant_id);
create index qr_tokens_active_idx on public.qr_tokens(token) where revoked_at is null;
create index orders_restaurant_id_idx on public.orders(restaurant_id);
create index orders_customer_id_idx on public.orders(customer_id);
create index orders_status_idx on public.orders(restaurant_id, status);
create index order_items_order_id_idx on public.order_items(order_id);
create index order_items_restaurant_id_idx on public.order_items(restaurant_id);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger set_users_updated_at
before update on public.users
for each row execute function public.set_updated_at();

create trigger set_restaurants_updated_at
before update on public.restaurants
for each row execute function public.set_updated_at();

create trigger set_menu_items_updated_at
before update on public.menu_items
for each row execute function public.set_updated_at();

create trigger set_qr_tokens_updated_at
before update on public.qr_tokens
for each row execute function public.set_updated_at();

create trigger set_orders_updated_at
before update on public.orders
for each row execute function public.set_updated_at();

create trigger set_order_items_updated_at
before update on public.order_items
for each row execute function public.set_updated_at();

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.users
    where id = auth.uid()
      and role = 'admin'
  );
$$;

create or replace function public.current_user_role()
returns public.user_role
language sql
stable
security definer
set search_path = public
as $$
  select role
  from public.users
  where id = auth.uid();
$$;

create or replace function public.owns_restaurant(target_restaurant_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.restaurants
    where id = target_restaurant_id
      and owner_id = auth.uid()
  );
$$;

alter table public.users enable row level security;
alter table public.restaurants enable row level security;
alter table public.menu_items enable row level security;
alter table public.orders enable row level security;
alter table public.order_items enable row level security;
alter table public.qr_tokens enable row level security;

create policy "Users can read their own profile"
on public.users for select
to authenticated
using (id = auth.uid() or public.is_admin());

create policy "Users can update their own profile"
on public.users for update
to authenticated
using (id = auth.uid() or public.is_admin())
with check (
  public.is_admin()
  or (
    id = auth.uid()
    and role = public.current_user_role()
  )
);

create policy "Users can create their own profile"
on public.users for insert
to authenticated
with check (
  public.is_admin()
  or (
    id = auth.uid()
    and role = 'customer'
  )
);

create policy "Anyone can read active restaurants"
on public.restaurants for select
to anon, authenticated
using (is_active or owner_id = auth.uid() or public.is_admin());

create policy "Owners can create restaurants"
on public.restaurants for insert
to authenticated
with check (owner_id = auth.uid() or public.is_admin());

create policy "Owners can update restaurants"
on public.restaurants for update
to authenticated
using (owner_id = auth.uid() or public.is_admin())
with check (owner_id = auth.uid() or public.is_admin());

create policy "Anyone can read available menu items"
on public.menu_items for select
to anon, authenticated
using (
  is_available
  or public.owns_restaurant(restaurant_id)
  or public.is_admin()
);

create policy "Owners can manage menu items"
on public.menu_items for all
to authenticated
using (public.owns_restaurant(restaurant_id) or public.is_admin())
with check (public.owns_restaurant(restaurant_id) or public.is_admin());

create policy "Anyone can read active qr tokens"
on public.qr_tokens for select
to anon, authenticated
using (
  revoked_at is null
  and (expires_at is null or expires_at > now())
);

create policy "Owners can manage qr tokens"
on public.qr_tokens for all
to authenticated
using (public.owns_restaurant(restaurant_id) or public.is_admin())
with check (public.owns_restaurant(restaurant_id) or public.is_admin());

create policy "Customers and owners can read orders"
on public.orders for select
to authenticated
using (
  customer_id = auth.uid()
  or public.owns_restaurant(restaurant_id)
  or public.is_admin()
);

create policy "Authenticated users can create orders"
on public.orders for insert
to authenticated
with check (
  customer_id = auth.uid()
  and exists (
    select 1
    from public.restaurants
    where restaurants.id = orders.restaurant_id
      and restaurants.is_active
  )
);

create policy "Owners can update orders"
on public.orders for update
to authenticated
using (public.owns_restaurant(restaurant_id) or public.is_admin())
with check (public.owns_restaurant(restaurant_id) or public.is_admin());

create policy "Customers and owners can read order items"
on public.order_items for select
to authenticated
using (
  public.owns_restaurant(restaurant_id)
  or public.is_admin()
  or exists (
    select 1
    from public.orders
    where orders.id = order_items.order_id
      and orders.customer_id = auth.uid()
  )
);

create policy "Customers can create order items for their orders"
on public.order_items for insert
to authenticated
with check (
  exists (
    select 1
    from public.orders
    where orders.id = order_items.order_id
      and orders.customer_id = auth.uid()
      and orders.restaurant_id = order_items.restaurant_id
      and orders.status = 'pending'
  )
);

create policy "Owners can update order items"
on public.order_items for update
to authenticated
using (public.owns_restaurant(restaurant_id) or public.is_admin())
with check (public.owns_restaurant(restaurant_id) or public.is_admin());

commit;
