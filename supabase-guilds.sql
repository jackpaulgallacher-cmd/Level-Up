-- Level Up: guilds. Safe to run again after updates. Run in Supabase > SQL Editor > New query (after supabase-friends.sql).
create table if not exists public.levelup_guilds (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 28),
  crest text not null default 'shield',
  color text not null default '#ffd23a',
  owner uuid not null references auth.users on delete cascade,
  created_at timestamptz not null default now()
);
create table if not exists public.levelup_guild_members (
  user_id uuid primary key references auth.users on delete cascade,
  guild_id uuid not null references public.levelup_guilds on delete cascade,
  role text not null default 'member',
  joined_at timestamptz not null default now()
);
create table if not exists public.levelup_guild_wins (
  guild_id uuid not null references public.levelup_guilds on delete cascade,
  week date not null,
  target text not null,
  at timestamptz not null default now(),
  primary key (guild_id, week, target)
);
create table if not exists public.levelup_guild_invites (
  guild_id uuid not null references public.levelup_guilds on delete cascade,
  user_id uuid not null references auth.users on delete cascade,
  from_id uuid references auth.users on delete set null,
  created_at timestamptz not null default now(),
  primary key (guild_id, user_id)
);
alter table public.levelup_guild_invites enable row level security;
-- Everything goes through the functions below; no direct table access.
alter table public.levelup_guilds enable row level security;
alter table public.levelup_guild_members enable row level security;
alter table public.levelup_guild_wins enable row level security;

create or replace function public.levelup_my_guild() returns jsonb
language plpgsql security definer set search_path = public as $$
declare gid uuid; res jsonb;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  select guild_id into gid from levelup_guild_members where user_id = auth.uid();
  if gid is null then return null; end if;
  select jsonb_build_object(
    'id', g.id, 'name', g.name, 'crest', g.crest, 'color', g.color, 'owner', g.owner, 'created_at', g.created_at,
    'members', coalesce((select jsonb_agg(jsonb_build_object('user_id', m.user_id, 'role', m.role, 'joined_at', m.joined_at, 'card', coalesce(p.card, '{}'::jsonb)) order by m.joined_at)
                from levelup_guild_members m left join levelup_public p on p.user_id = m.user_id where m.guild_id = g.id), '[]'::jsonb),
    'wins', coalesce((select jsonb_agg(jsonb_build_object('week', w.week, 'target', w.target) order by w.week) from levelup_guild_wins w where w.guild_id = g.id), '[]'::jsonb),
    'invites', coalesce((select jsonb_agg(jsonb_build_object('user_id', i.user_id, 'card', coalesce(p.card, '{}'::jsonb)) order by i.created_at)
                from levelup_guild_invites i left join levelup_public p on p.user_id = i.user_id where i.guild_id = g.id), '[]'::jsonb))
  into res from levelup_guilds g where g.id = gid;
  return res;
end $$;

create or replace function public.levelup_create_guild(gname text, gcrest text, gcolor text) returns uuid
language plpgsql security definer set search_path = public as $$
declare gid uuid;
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  if exists (select 1 from levelup_guild_members where user_id = auth.uid()) then raise exception 'You are already in a guild. Leave it first.'; end if;
  insert into levelup_guilds(name, crest, color, owner) values (left(trim(gname), 28), left(coalesce(gcrest, 'shield'), 20), left(coalesce(gcolor, '#ffd23a'), 9), auth.uid()) returning id into gid;
  insert into levelup_guild_members(user_id, guild_id, role) values (auth.uid(), gid, 'leader');
  return gid;
end $$;

create or replace function public.levelup_guild_add(fid uuid) returns void
language plpgsql security definer set search_path = public as $$
declare gid uuid;
begin
  select guild_id into gid from levelup_guild_members where user_id = auth.uid();
  if gid is null then raise exception 'You are not in a guild'; end if;
  if (select owner from levelup_guilds where id = gid) <> auth.uid() then raise exception 'Only the guild leader can invite members'; end if;
  if fid = auth.uid() then raise exception 'You are already in the guild'; end if;
  if not exists (select 1 from levelup_friends where user_id = auth.uid() and friend_id = fid) then raise exception 'You can only add your friends'; end if;
  if exists (select 1 from levelup_guild_members where user_id = fid) then raise exception 'They are already in a guild'; end if;
  if (select count(*) from levelup_guild_members where guild_id = gid) >= 20 then raise exception 'Guilds hold up to 20 members'; end if;
  insert into levelup_guild_invites(guild_id, user_id, from_id) values (gid, fid, auth.uid()) on conflict do nothing;
end $$;

create or replace function public.levelup_guild_leave() returns void
language plpgsql security definer set search_path = public as $$
declare gid uuid; nxt uuid;
begin
  select guild_id into gid from levelup_guild_members where user_id = auth.uid();
  if gid is null then return; end if;
  delete from levelup_guild_members where user_id = auth.uid();
  if not exists (select 1 from levelup_guild_members where guild_id = gid) then delete from levelup_guilds where id = gid; return; end if;
  if (select owner from levelup_guilds where id = gid) = auth.uid() then
    select user_id into nxt from levelup_guild_members where guild_id = gid order by joined_at limit 1;
    update levelup_guilds set owner = nxt where id = gid;
    update levelup_guild_members set role = 'leader' where user_id = nxt;
  end if;
end $$;

create or replace function public.levelup_guild_kick(fid uuid) returns void
language plpgsql security definer set search_path = public as $$
declare gid uuid;
begin
  select id into gid from levelup_guilds where owner = auth.uid();
  if gid is null then raise exception 'Only the guild leader can remove members'; end if;
  if fid = auth.uid() then raise exception 'Use Leave guild instead'; end if;
  delete from levelup_guild_members where user_id = fid and guild_id = gid;
end $$;

create or replace function public.levelup_guild_edit(gname text, gcrest text, gcolor text) returns void
language plpgsql security definer set search_path = public as $$
begin
  update levelup_guilds set name = left(trim(gname), 28), crest = left(coalesce(gcrest, crest), 20), color = left(coalesce(gcolor, color), 9) where owner = auth.uid();
  if not found then raise exception 'Only the guild leader can edit the guild'; end if;
end $$;

-- Records that the guild hit a weekly target. Any member can report it; the app checks the numbers.
create or replace function public.levelup_guild_win(wk date, tgt text) returns void
language plpgsql security definer set search_path = public as $$
declare gid uuid;
begin
  select guild_id into gid from levelup_guild_members where user_id = auth.uid();
  if gid is null or tgt not in ('sessions','steps','quests','all') or wk > current_date or wk < current_date - 14 then return; end if;
  insert into levelup_guild_wins(guild_id, week, target) values (gid, wk, tgt) on conflict do nothing;
end $$;


-- Invites waiting for me (only shown while I'm not in a guild).
create or replace function public.levelup_my_invites() returns jsonb
language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Sign in first'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('guild_id', g.id, 'name', g.name, 'crest', g.crest, 'color', g.color,
      'members', (select count(*) from levelup_guild_members m where m.guild_id = g.id),
      'from', coalesce((select p.card->>'name' from levelup_public p where p.user_id = i.from_id), 'A friend')) order by i.created_at)
    from levelup_guild_invites i join levelup_guilds g on g.id = i.guild_id where i.user_id = auth.uid()), '[]'::jsonb);
end $$;

create or replace function public.levelup_guild_accept(gid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not exists (select 1 from levelup_guild_invites where guild_id = gid and user_id = auth.uid()) then raise exception 'That invite has expired'; end if;
  if exists (select 1 from levelup_guild_members where user_id = auth.uid()) then raise exception 'You are already in a guild. Leave it first.'; end if;
  if (select count(*) from levelup_guild_members where guild_id = gid) >= 20 then raise exception 'That guild is full'; end if;
  insert into levelup_guild_members(user_id, guild_id) values (auth.uid(), gid);
  delete from levelup_guild_invites where user_id = auth.uid();
end $$;

create or replace function public.levelup_guild_decline(gid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from levelup_guild_invites where guild_id = gid and user_id = auth.uid();
end $$;

create or replace function public.levelup_guild_uninvite(fid uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  delete from levelup_guild_invites i using levelup_guilds g where i.guild_id = g.id and g.owner = auth.uid() and i.user_id = fid;
end $$;

do $$ declare f text; begin
  foreach f in array array['levelup_my_guild()','levelup_create_guild(text,text,text)','levelup_guild_add(uuid)','levelup_guild_leave()','levelup_guild_kick(uuid)','levelup_guild_edit(text,text,text)','levelup_guild_win(date,text)','levelup_my_invites()','levelup_guild_accept(uuid)','levelup_guild_decline(uuid)','levelup_guild_uninvite(uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
