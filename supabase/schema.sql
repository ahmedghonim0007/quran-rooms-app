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

create table if not exists messages (
  id         uuid primary key default gen_random_uuid(),
  thread_id  uuid not null references threads(id) on delete cascade,
  sender_id  uuid not null references profiles(id) on delete cascade,
  body       text not null check (char_length(body) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index if not exists messages_thread_idx on messages(thread_id, created_at desc);

-- ---------------------------------------------------------------- reports
create table if not exists reports (
  id          uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references profiles(id) on delete cascade,
  target_id   uuid not null references profiles(id) on delete cascade,
  reason      text not null,
  detail      text not null default '',
  created_at  timestamptz not null default now(),
  unique (reporter_id, target_id)
);

-- five reports close the account; the threshold lives in app_config
create or replace function close_reported_profile() returns trigger
language plpgsql security definer as $$
declare limit_n int;
begin
  select coalesce(value::int, 5) into limit_n from app_config where key = 'report_threshold';
  if (select count(*) from reports r where r.target_id = new.target_id) >= limit_n then
    update profiles set closed = true where id = new.target_id;
  end if;
  return new;
end $$;

drop trigger if exists trg_close_reported on reports;
create trigger trg_close_reported after insert on reports
  for each row execute function close_reported_profile();

-- ---------------------------------------------------------------- helpers
create or replace function my_gender() returns text
language sql stable security definer as $$
  select gender from profiles where id = auth.uid();
$$;

create or replace function in_thread(t uuid) returns boolean
language sql stable security definer as $$
  select exists (select 1 from threads where id = t and (a_id = auth.uid() or b_id = auth.uid()));
$$;

-- ---------------------------------------------------------------- RLS
alter table profiles enable row level security;
alter table follows  enable row level security;
alter table threads  enable row level security;
alter table messages enable row level security;
alter table reports  enable row level security;
alter table app_config enable row level security;

-- people list: only the same gender, never closed accounts
drop policy if exists profiles_read_same_gender on profiles;
create policy profiles_read_same_gender on profiles for select to authenticated
  using (id = auth.uid() or (gender = my_gender() and closed = false));

drop policy if exists profiles_insert_self on profiles;
create policy profiles_insert_self on profiles for insert to authenticated
  with check (id = auth.uid());

drop policy if exists profiles_update_self on profiles;
create policy profiles_update_self on profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists follows_own on follows;
create policy follows_own on follows for all to authenticated
  using (follower_id = auth.uid()) with check (follower_id = auth.uid());

drop policy if exists threads_participant on threads;
create policy threads_participant on threads for select to authenticated
  using (a_id = auth.uid() or b_id = auth.uid());

drop policy if exists threads_create on threads;
create policy threads_create on threads for insert to authenticated
  with check (a_id = auth.uid() or b_id = auth.uid());

drop policy if exists messages_read on messages;
create policy messages_read on messages for select to authenticated
  using (in_thread(thread_id));

drop policy if exists messages_send on messages;
create policy messages_send on messages for insert to authenticated
  with check (sender_id = auth.uid() and in_thread(thread_id));

drop policy if exists reports_insert on reports;
create policy reports_insert on reports for insert to authenticated
  with check (reporter_id = auth.uid());

drop policy if exists config_read on app_config;
create policy config_read on app_config for select to authenticated using (true);

-- ---------------------------------------------------------------- ratings
-- Store ratings and written reviews. One row per submission; the site and the
-- app both write here, so the numbers stay in one place.
create table if not exists app_ratings (
  id         uuid primary key default gen_random_uuid(),
  app_id     text not null default 'quran-rooms',
  user_id    uuid references profiles(id) on delete set null,
  stars      int  not null check (stars between 1 and 5),
  body       text not null default '' check (char_length(body) <= 2000),
  author     text not null default '' check (char_length(author) <= 40),
  created_at timestamptz not null default now()
);
create index if not exists app_ratings_app_idx on app_ratings(app_id, created_at desc);

alter table app_ratings enable row level security;

-- anyone may read ratings and add one, including visitors who are not signed in
drop policy if exists ratings_read on app_ratings;
create policy ratings_read on app_ratings for select to anon, authenticated using (true);

drop policy if exists ratings_insert on app_ratings;
create policy ratings_insert on app_ratings for insert to anon, authenticated
  with check (stars between 1 and 5 and char_length(body) <= 2000);

-- average and count per app, for the store page
create or replace view app_rating_summary
with (security_invoker = true) as
  select app_id, round(avg(stars)::numeric, 2) as avg_stars, count(*)::int as ratings
  from app_ratings group by app_id;
