-- Apply after taking a normal Supabase backup.
-- Required by backend/supabase.js onConflict: 'mongo_id'.

create table if not exists public.production (
  id uuid primary key default gen_random_uuid(),
  mongo_id text,
  machine_id text not null,
  shift text not null check (shift in ('A', 'B', 'C')),
  units_produced integer not null default 0 check (units_produced >= 0),
  units_defective integer not null default 0 check (units_defective >= 0),
  defect_type text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.deliveries add column if not exists mongo_id text;
alter table public.production add column if not exists mongo_id text;
alter table public.inventory_items add column if not exists mongo_id text;
alter table public.deliveries add column if not exists batch_no text;
alter table public.deliveries add column if not exists sku text;
alter table public.deliveries add column if not exists product_name text;
alter table public.deliveries add column if not exists product_type text;
alter table public.deliveries add column if not exists qty integer;
alter table public.deliveries add column if not exists bad_sector_count integer default 0;
alter table public.deliveries add column if not exists thermal_peak_c numeric default 0;
alter table public.deliveries add column if not exists throttle_events integer default 0;
alter table public.deliveries add column if not exists fail_reasons text default '';
alter table public.deliveries add column if not exists review_note text default '';

create unique index if not exists deliveries_mongo_id_unique
  on public.deliveries (mongo_id) where mongo_id is not null;
create unique index if not exists production_mongo_id_unique
  on public.production (mongo_id) where mongo_id is not null;
create unique index if not exists inventory_items_mongo_id_unique
  on public.inventory_items (mongo_id) where mongo_id is not null;
create unique index if not exists deliveries_batch_no_unique
  on public.deliveries (batch_no) where batch_no is not null;

alter table public.deliveries drop constraint if exists deliveries_status_check;
alter table public.deliveries
  add constraint deliveries_status_check
  check (status in (
    'Pending', 'Passed', 'Quarantined', 'Released',
    'pending', 'passed', 'quarantined', 'released'
  ));

alter table public.deliveries disable row level security;
alter table public.production disable row level security;
alter table public.inventory_items disable row level security;

notify pgrst, 'reload schema';
