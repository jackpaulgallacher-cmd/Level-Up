-- Level Up: friends and squad quests. Run once in Supabase > SQL Editor > New query.
create table if not exists public.levelup_public (
  user_id uuid primary key references auth.users on delete cascade,
  code text unique not null,
  card jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);
create table if not exists public.levelup_friends (
  user_id uuid not null references auth.users on delete cascade,
  friend_id uuid not null references auth.users on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, friend_id)
);
grant select, insert, update, delete on public.levelup_public to authenticated;
grant select on public.levelup_friends to authenticated;
alter table public.levelup_public enable row level security;
alter table public.levelup_friends enable row level security;

drop policy if exists "own card" on public.levelup_public;
create policy "own card" on public.levelup_public for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
drop policy if exists "friends read cards" on public.levelup_public;
create policy "friends read cards" on public.levelup_public for select
  using (exists (select 1 from public.levelup_friends f where f.user_id = auth.uid() and f.friend_id = levelup_public.user_id));
drop policy if exists "own friend list" on public.levelup_friends;
create policy "own friend list" on public.levelup_friends for select using (auth.uid() = user_id);

create or replace function public.levelup_add_friend(friend_code text) returns uuid
language plpgsql security definer set search_path = public as $$
declare fid uuid;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  select user_id into fid from public.levelup_public where code = upper(trim(friend_code));
  if fid is null then raise exception 'No one has that friend code'; end if;
  if fid = auth.uid() then raise exception 'That is your own code'; end if;
  insert into public.levelup_friends(user_id, friend_id) values (auth.uid(), fid), (fid, auth.uid()) on conflict do nothing;
  return fid;
end $$;

create or replace function public.levelup_remove_friend(fid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from public.levelup_friends where (user_id = auth.uid() and friend_id = fid) or (user_id = fid and friend_id = auth.uid());
end $$;

revoke all on function public.levelup_add_friend(text) from public, anon;
revoke all on function public.levelup_remove_friend(uuid) from public, anon;
grant execute on function public.levelup_add_friend(text) to authenticated;
grant execute on function public.levelup_remove_friend(uuid) to authenticated;
