-- WorkingHours: Supabase schema
-- Paste this whole file into Supabase → SQL Editor → New query → Run.

create extension if not exists pgcrypto;

-- Tasks (categories) with a colour --------------------------------------
create table if not exists public.tasks (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  name        text not null,
  color       text not null default '#5b6cf0',
  sort        int  not null default 0,
  archived    boolean not null default false,
  created_at  timestamptz not null default now()
);

-- Work blocks -------------------------------------------------------------
-- end_at is null while the block is running.
create table if not exists public.blocks (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  task_id     uuid references public.tasks on delete set null,
  description text not null default '',
  details     text not null default '',
  start_at    timestamptz not null default now(),
  end_at      timestamptz,
  created_at  timestamptz not null default now()
);
create index if not exists blocks_user_start on public.blocks (user_id, start_at desc);
-- Only one running block per user (protects against starting on two devices at once)
create unique index if not exists blocks_one_running on public.blocks (user_id) where end_at is null;

-- Pauses inside a block -----------------------------------------------------
-- end_at is null while paused.
create table if not exists public.pauses (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users on delete cascade,
  block_id    uuid not null references public.blocks on delete cascade,
  start_at    timestamptz not null default now(),
  end_at      timestamptz
);
create index if not exists pauses_block on public.pauses (block_id);

-- Row level security: each user only sees their own rows ---------------------
alter table public.tasks  enable row level security;
alter table public.blocks enable row level security;
alter table public.pauses enable row level security;

drop policy if exists own_tasks  on public.tasks;
drop policy if exists own_blocks on public.blocks;
drop policy if exists own_pauses on public.pauses;
create policy own_tasks  on public.tasks  for all using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy own_blocks on public.blocks for all using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy own_pauses on public.pauses for all using (user_id = auth.uid()) with check (user_id = auth.uid());

grant select, insert, update, delete on public.tasks, public.blocks, public.pauses to authenticated;

-- Convenience view (handy for Claude / SQL): one row per block with net duration.
-- Change the time zone if you are not in Central Europe.
create or replace view public.block_durations with (security_invoker = true) as
select
  b.id,
  b.user_id,
  b.description,
  b.details,
  t.name  as task,
  t.color as task_color,
  b.start_at,
  b.end_at,
  b.end_at is null as running,
  (b.start_at at time zone 'Europe/Prague')::date                    as day,
  extract(isoyear from b.start_at at time zone 'Europe/Prague')::int as iso_year,
  extract(week    from b.start_at at time zone 'Europe/Prague')::int as iso_week,
  greatest(0,
    extract(epoch from (coalesce(b.end_at, now()) - b.start_at))
    - coalesce((
        select sum(greatest(0, extract(epoch from (
                 least(coalesce(p.end_at, now()), coalesce(b.end_at, now()))
               - greatest(p.start_at, b.start_at)))))
        from public.pauses p where p.block_id = b.id), 0)
  )::int as net_seconds
from public.blocks b
left join public.tasks t on t.id = b.task_id;

grant select on public.block_durations to authenticated;

-- Live sync between devices ------------------------------------------------
do $$
begin
  begin alter publication supabase_realtime add table public.tasks;  exception when others then null; end;
  begin alter publication supabase_realtime add table public.blocks; exception when others then null; end;
  begin alter publication supabase_realtime add table public.pauses; exception when others then null; end;
end $$;
