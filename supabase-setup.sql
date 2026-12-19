-- Run this once in Supabase: SQL Editor → New query → paste → Run.
create table if not exists public.levelup_docs (
  user_id uuid not null default auth.uid() references auth.users on delete cascade,
  key text not null,
  data jsonb not null,
  updated_at timestamptz not null default now(),
  primary key (user_id, key)
);
alter table public.levelup_docs enable row level security;
drop policy if exists "Only you can see and change your own save" on public.levelup_docs;
create policy "Only you can see and change your own save" on public.levelup_docs
  for all to authenticated
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);
