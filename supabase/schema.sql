-- Tehnoprime remarks board: tables, rules, live updates and the screenshot bucket.
-- Run once in Supabase: SQL Editor -> New query -> paste -> Run. Safe to run again.

create table if not exists public.members (
  user_id uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40)
);

create table if not exists public.items (
  id text primary key check (char_length(id) between 3 and 64),
  title text not null check (char_length(btrim(title)) between 1 and 140),
  section text not null default '' check (char_length(section) <= 60),
  kind text not null default '' check (char_length(kind) <= 40),
  body text not null default '' check (char_length(body) <= 8000),
  shots text[] not null default '{}' check (cardinality(shots) <= 30),
  status text not null default 'todo' check (status in ('todo', 'redo', 'done')),
  author_id uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by uuid default auth.uid() references auth.users(id),
  deleted_at timestamptz
);
create index if not exists items_live_idx on public.items (created_at desc) where deleted_at is null;

create table if not exists public.notes (
  id text primary key check (char_length(id) between 3 and 64),
  item_id text not null references public.items(id) on delete cascade,
  type text not null check (type in ('rework', 'status')),
  status text check (status in ('todo', 'redo', 'done')),
  from_status text check (from_status in ('todo', 'redo', 'done')),
  text text check (char_length(text) <= 6000),
  shots text[] not null default '{}' check (cardinality(shots) <= 30),
  author_id uuid not null default auth.uid() references auth.users(id),
  created_at timestamptz not null default now(),
  check (type <> 'rework' or char_length(btrim(coalesce(text, ''))) > 0)
);
create index if not exists notes_item_idx on public.notes (item_id, created_at);

-- Only two accounts may ever exist: the owner and the manager. A third sign-up is refused.
create or replace function public.limit_signups() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (select count(*) from auth.users) >= 2 then
    raise exception 'Регистрация закрыта';
  end if;
  return new;
end $$;
drop trigger if exists limit_signups on auth.users;
create trigger limit_signups before insert on auth.users for each row execute function public.limit_signups();

-- The server, not the browser, stamps who and when.
create or replace function public.stamp_item() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    new.author_id := auth.uid();
    new.created_at := now();
  else
    new.author_id := old.author_id;
    new.created_at := old.created_at;
  end if;
  new.updated_at := now();
  new.updated_by := auth.uid();
  return new;
end $$;
drop trigger if exists items_stamp on public.items;
create trigger items_stamp before insert or update on public.items for each row execute function public.stamp_item();

create or replace function public.stamp_note() returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.author_id := auth.uid();
  new.created_at := now();
  return new;
end $$;
drop trigger if exists notes_stamp on public.notes;
create trigger notes_stamp before insert on public.notes for each row execute function public.stamp_note();

-- The Data API sees these tables only for signed-in people; the rules below narrow it further.
grant usage on schema public to authenticated;
grant select, insert, update on public.items to authenticated;
grant select, insert, delete on public.notes to authenticated;
grant select, insert, update on public.members to authenticated;
revoke all on public.items, public.notes, public.members from anon;

-- Only signed-in people (the two accounts) can read or change anything.
alter table public.members enable row level security;
alter table public.items enable row level security;
alter table public.notes enable row level security;

drop policy if exists members_read on public.members;
create policy members_read on public.members for select to authenticated using (true);
drop policy if exists members_write_own on public.members;
create policy members_write_own on public.members for insert to authenticated with check (user_id = auth.uid());
drop policy if exists members_update_own on public.members;
create policy members_update_own on public.members for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

drop policy if exists items_read on public.items;
create policy items_read on public.items for select to authenticated using (true);
drop policy if exists items_insert on public.items;
create policy items_insert on public.items for insert to authenticated with check (true);
drop policy if exists items_update on public.items;
create policy items_update on public.items for update to authenticated using (true) with check (true);
-- No delete policy: a removed remark is only marked deleted_at and can be brought back.

drop policy if exists notes_read on public.notes;
create policy notes_read on public.notes for select to authenticated using (true);
drop policy if exists notes_insert on public.notes;
create policy notes_insert on public.notes for insert to authenticated with check (true);
drop policy if exists notes_delete_status on public.notes;
create policy notes_delete_status on public.notes for delete to authenticated using (type = 'status' and author_id = auth.uid());

-- Live updates for both browsers.
do $$ begin
  begin alter publication supabase_realtime add table public.items; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.notes; exception when duplicate_object then null; end;
  begin alter publication supabase_realtime add table public.members; exception when duplicate_object then null; end;
end $$;
alter table public.notes replica identity full;

-- Private bucket for screenshots: 20 MB, images only.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('shots', 'shots', false, 20971520, array['image/png', 'image/jpeg', 'image/webp', 'image/gif'])
on conflict (id) do update set public = false, file_size_limit = excluded.file_size_limit, allowed_mime_types = excluded.allowed_mime_types;

drop policy if exists shots_read on storage.objects;
create policy shots_read on storage.objects for select to authenticated using (bucket_id = 'shots');
drop policy if exists shots_upload on storage.objects;
create policy shots_upload on storage.objects for insert to authenticated with check (bucket_id = 'shots');
