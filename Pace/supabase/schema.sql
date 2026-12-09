-- Each assignment belongs to exactly one Supabase Auth user.
create table if not exists public.assignments (
  id uuid primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  title text not null check (char_length(trim(title)) between 1 and 80),
  course text not null default '',
  due_at timestamptz not null,
  completed boolean not null default false,
  completed_at timestamptz,
  is_deleted boolean not null default false,
  updated_at timestamptz not null default now()
);

-- Also upgrades existing installations when this schema is run again.
alter table public.assignments
  add column if not exists completed_at timestamptz;

create table if not exists public.user_settings (
  user_id uuid primary key references auth.users (id) on delete cascade,
  completed_retention_limit integer not null default 0
    check (completed_retention_limit in (0, 25, 50, 100, 300)),
  updated_at timestamptz not null default now()
);

alter table public.user_settings enable row level security;
grant select, insert, update on public.user_settings to authenticated;

drop policy if exists "read own settings" on public.user_settings;
create policy "read own settings"
  on public.user_settings for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "insert own settings" on public.user_settings;
create policy "insert own settings"
  on public.user_settings for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "update own settings" on public.user_settings;
create policy "update own settings"
  on public.user_settings for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create index if not exists assignments_user_due_idx
  on public.assignments (user_id, due_at)
  where is_deleted = false;

alter table public.assignments enable row level security;

grant select, insert, update, delete on public.assignments to authenticated;

drop policy if exists "read own assignments" on public.assignments;
create policy "read own assignments"
  on public.assignments for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists "insert own assignments" on public.assignments;
create policy "insert own assignments"
  on public.assignments for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists "update own assignments" on public.assignments;
create policy "update own assignments"
  on public.assignments for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

drop policy if exists "delete own assignments" on public.assignments;
create policy "delete own assignments"
  on public.assignments for delete to authenticated
  using ((select auth.uid()) = user_id);

-- Enable cross-device updates for supabase_flutter's realtime stream.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'assignments'
  ) then
    alter publication supabase_realtime add table public.assignments;
  end if;
end
$$;
