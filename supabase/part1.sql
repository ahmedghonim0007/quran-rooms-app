-- غرف التلاوة — social backend schema (Supabase / Postgres)
-- Free plan. Every rule here is enforced in the database, not in the app.

create extension if not exists "pgcrypto";

-- ---------------------------------------------------------------- config
create table if not exists app_config (
  key   text primary key,
  value text not null
);
insert into app_config(key, value) values ('report_threshold', '5')
  on conflict (key) do nothing;

-- ---------------------------------------------------------------- profiles
create table if not exists profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  name        text not null check (char_length(name) between 1 and 40),
  age         int  not null check (age between 13 and 100),
  gender      text not null check (gender in ('male', 'female')),
  country     text not null,
  photo_url   text,
  bio         text not null default '' check (char_length(bio) <= 500),
  code        char(6) not null unique,
  closed      boolean not null default false,
  created_at  timestamptz not null default now()
);

-- permanent 6-digit code, generated once, never changing
create or replace function set_profile_code() returns trigger
language plpgsql as $$
declare candidate char(6);
begin
  if new.code is not null and length(new.code) = 6 then return new; end if;
  loop
    candidate := lpad((floor(random() * 1000000))::int::text, 6, '0');
    exit when not exists (select 1 from profiles p where p.code = candidate);
  end loop;
  new.code := candidate;
  return new;
end $$;

drop trigger if exists trg_profile_code on profiles;
create trigger trg_profile_code before insert on profiles
  for each row execute function set_profile_code();

-- ---------------------------------------------------------------- follows
create table if not exists follows (
  follower_id uuid not null references profiles(id) on delete cascade,
  target_id   uuid not null references profiles(id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (follower_id, target_id),
  check (follower_id <> target_id)
);
create index if not exists follows_target_idx on follows(target_id);

-- ---------------------------------------------------------------- chat
create table if not exists threads (
  id         uuid primary key default gen_random_uuid(),
  a_id       uuid not null references profiles(id) on delete cascade,
  b_id       uuid not null references profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  unique (a_id, b_id),
  check (a_id <> b_id)
);