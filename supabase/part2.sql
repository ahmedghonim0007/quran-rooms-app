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