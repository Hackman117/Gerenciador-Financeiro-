-- Reusable named sources for income transactions. Applying this migration is
-- optional for local-only use; do not place service-role credentials in app code.
create table if not exists public.income_sources (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 80),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id)
);

alter table public.transactions
  add column if not exists income_source_id text;

alter table public.transactions
  drop constraint if exists transactions_user_income_source_fk;
alter table public.transactions
  add constraint transactions_user_income_source_fk
  foreign key (user_id, income_source_id)
  references public.income_sources(user_id, id);

alter table public.transactions
  drop constraint if exists transactions_income_source_type_check;
alter table public.transactions
  add constraint transactions_income_source_type_check
  check (income_source_id is null or type = 'income');

create index if not exists income_sources_user_updated_idx
  on public.income_sources(user_id, updated_at);
create index if not exists transactions_user_income_source_idx
  on public.transactions(user_id, income_source_id)
  where income_source_id is not null;

alter table public.income_sources enable row level security;
grant select, insert, update on public.income_sources to authenticated;
create policy income_sources_owner_only
on public.income_sources for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create trigger income_sources_reject_stale
before update on public.income_sources
for each row execute function public.reject_stale_sync_update();
create trigger income_sources_broadcast_insert_delete
after insert or delete on public.income_sources
for each row execute function public.broadcast_sync_invalidation();
create trigger income_sources_broadcast_update
after update on public.income_sources
for each row when (old.updated_at is distinct from new.updated_at)
execute function public.broadcast_sync_invalidation();
