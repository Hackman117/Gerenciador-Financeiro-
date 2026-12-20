-- Explicit links from expense transactions to the income transactions that
-- funded them. Apply through the normal reviewed Supabase migration workflow.
create table if not exists public.funding_allocations (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  expense_transaction_id text not null,
  income_transaction_id text not null,
  amount integer not null check (amount > 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id),
  foreign key (user_id, expense_transaction_id)
    references public.transactions(user_id, id) on delete cascade,
  foreign key (user_id, income_transaction_id)
    references public.transactions(user_id, id) on delete cascade,
  check (expense_transaction_id <> income_transaction_id)
);

create index if not exists funding_allocations_expense_idx
  on public.funding_allocations(user_id, expense_transaction_id)
  where deleted_at is null;
create index if not exists funding_allocations_income_idx
  on public.funding_allocations(user_id, income_transaction_id)
  where deleted_at is null;
create index if not exists funding_allocations_user_updated_idx
  on public.funding_allocations(user_id, updated_at);

alter table public.funding_allocations enable row level security;
grant select, insert, update on public.funding_allocations to authenticated;

create policy funding_allocations_owner_only
on public.funding_allocations for all to authenticated
using (
  (select auth.uid()) = user_id
  and exists (
    select 1 from public.transactions expense
    where expense.user_id = (select auth.uid())
      and expense.id = expense_transaction_id
      and expense.type = 'expense'
  )
  and exists (
    select 1 from public.transactions income
    where income.user_id = (select auth.uid())
      and income.id = income_transaction_id
      and income.type = 'income'
  )
)
with check (
  (select auth.uid()) = user_id
  and amount > 0
  and exists (
    select 1 from public.transactions expense
    where expense.user_id = (select auth.uid())
      and expense.id = expense_transaction_id
      and expense.type = 'expense'
  )
  and exists (
    select 1 from public.transactions income
    where income.user_id = (select auth.uid())
      and income.id = income_transaction_id
      and income.type = 'income'
  )
);

create trigger funding_allocations_reject_stale
before update on public.funding_allocations
for each row execute function public.reject_stale_sync_update();

create trigger funding_allocations_broadcast_insert_delete
after insert or delete on public.funding_allocations
for each row execute function public.broadcast_sync_invalidation();

create trigger funding_allocations_broadcast_update
after update on public.funding_allocations
for each row
when (old.updated_at is distinct from new.updated_at)
execute function public.broadcast_sync_invalidation();