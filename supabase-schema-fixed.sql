-- AgriLait Database Schema

-- Enable UUID extension
create extension if not exists "uuid-ossp";

-- PROFILES table (linked to auth.users)
create table public.profiles (
  id uuid references auth.users on delete cascade primary key,
  full_name text,
  email text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- FARMS table
create table public.farms (
  id uuid default uuid_generate_v4() primary key,
  user_id uuid references public.profiles(id) on delete cascade not null,
  farm_name text not null,
  owner_name text,
  country text,
  region text,
  farm_area_ha numeric,
  years_operation integer,
  production_type text,
  ownership_status text,
  gps_coordinates text,
  description text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- HERD table
create table public.herd (
  id uuid default uuid_generate_v4() primary key,
  farm_id uuid references public.farms(id) on delete cascade not null,
  total_animals integer,
  lactating_cows integer,
  dry_cows integer,
  calves integer,
  heifers integer,
  pregnant_cows integer,
  breed text,
  avg_body_weight_kg numeric,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- MILK PRODUCTION table
create table public.milk_production (
  id uuid default uuid_generate_v4() primary key,
  farm_id uuid references public.farms(id) on delete cascade not null,
  daily_yield_liters numeric,
  yield_per_cow_liters numeric,
  milk_fat_pct numeric,
  milk_protein_pct numeric,
  scc_thousands numeric,
  milk_price_per_liter numeric,
  recorded_date date default current_date,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- FEEDING table
create table public.feeding (
  id uuid default uuid_generate_v4() primary key,
  farm_id uuid references public.farms(id) on delete cascade not null,
  forage_types text,
  concentrate_feeds text,
  daily_feed_cost numeric,
  feed_cost_per_liter numeric,
  silage_stock_days integer,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- REPRODUCTION table
create table public.reproduction (
  id uuid default uuid_generate_v4() primary key,
  farm_id uuid references public.farms(id) on delete cascade not null,
  breeding_method text,
  conception_rate_pct numeric,
  calving_interval_days integer,
  pregnancy_rate_pct numeric,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- HEALTH table
create table public.health (
  id uuid default uuid_generate_v4() primary key,
  farm_id uuid references public.farms(id) on delete cascade not null,
  mastitis_cases_monthly integer,
  mortality_rate_pct numeric,
  veterinary_cost_monthly numeric,
  vaccination_status text,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- FINANCIALS table
create table public.financials (
  id uuid default uuid_generate_v4() primary key,
  farm_id uuid references public.farms(id) on delete cascade not null,
  monthly_revenue numeric,
  feed_cost_monthly numeric,
  labor_cost_monthly numeric,
  veterinary_cost_monthly numeric,
  other_costs_monthly numeric,
  net_profit_monthly numeric,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- ROW LEVEL SECURITY
alter table public.profiles enable row level security;
alter table public.farms enable row level security;
alter table public.herd enable row level security;
alter table public.milk_production enable row level security;
alter table public.feeding enable row level security;
alter table public.reproduction enable row level security;
alter table public.health enable row level security;
alter table public.financials enable row level security;

-- POLICIES: users can only see/edit their own data
create policy "Users can view own profile" on public.profiles for select using (auth.uid() = id);
create policy "Users can update own profile" on public.profiles for update using (auth.uid() = id);
create policy "Users can insert own profile" on public.profiles for insert with check (auth.uid() = id);

create policy "Users can view own farms" on public.farms for select using (auth.uid() = user_id);
create policy "Users can insert own farms" on public.farms for insert with check (auth.uid() = user_id);
create policy "Users can update own farms" on public.farms for update using (auth.uid() = user_id);
create policy "Users can delete own farms" on public.farms for delete using (auth.uid() = user_id);

create policy "Users can manage own herd" on public.herd for all using (
  auth.uid() = (select user_id from public.farms where id = farm_id)
);
create policy "Users can manage own milk" on public.milk_production for all using (
  auth.uid() = (select user_id from public.farms where id = farm_id)
);
create policy "Users can manage own feeding" on public.feeding for all using (
  auth.uid() = (select user_id from public.farms where id = farm_id)
);
create policy "Users can manage own repro" on public.reproduction for all using (
  auth.uid() = (select user_id from public.farms where id = farm_id)
);
create policy "Users can manage own health" on public.health for all using (
  auth.uid() = (select user_id from public.farms where id = farm_id)
);
create policy "Users can manage own financials" on public.financials for all using (
  auth.uid() = (select user_id from public.farms where id = farm_id)
);

-- AUTO-CREATE PROFILE on signup
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (id, full_name, email)
  values (new.id, new.raw_user_meta_data->>'full_name', new.email);
  return new;
end;
$$ language plpgsql security definer;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_new_user();


-- PERFORMANCE INDEXES (add these to your Supabase SQL editor)
-- These speed up all queries that filter by farm_id or user_id
create index if not exists idx_farms_user_id on public.farms(user_id);
create index if not exists idx_herd_farm_id on public.herd(farm_id);
create index if not exists idx_milk_production_farm_id on public.milk_production(farm_id);
create index if not exists idx_feeding_farm_id on public.feeding(farm_id);
create index if not exists idx_reproduction_farm_id on public.reproduction(farm_id);
create index if not exists idx_health_farm_id on public.health(farm_id);
create index if not exists idx_financials_farm_id on public.financials(farm_id);
create index if not exists idx_milk_production_date on public.milk_production(farm_id, recorded_date desc);
