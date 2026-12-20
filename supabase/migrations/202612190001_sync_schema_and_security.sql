-- Remote schema for the existing local-first Drift sync contract.
-- Apply with `supabase db push` only after reviewing the target project.

create table if not exists public.accounts (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  type text not null default 'checking',
  icon text not null default 'wallet',
  color bigint not null default 0,
  initial_balance integer not null default 0,
  include_in_total boolean not null default true,
  is_default boolean not null default false,
  archived boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id)
);

create table if not exists public.categories (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  type text not null,
  icon text not null default 'other',
  color bigint not null default 0,
  is_default boolean not null default false,
  status text not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id)
);

create table if not exists public.subcategories (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  category_id text not null,
  name text not null check (char_length(name) between 1 and 60),
  icon text not null default 'tag',
  color bigint not null default 0,
  status text not null default 'active',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id),
  foreign key (user_id, category_id)
    references public.categories(user_id, id) on delete cascade
);

create table if not exists public.transactions (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  account_id text not null,
  to_account_id text,
  category_id text,
  subcategory_id text,
  type text not null,
  amount integer not null check (amount >= 0),
  description text not null default '',
  notes text not null default '',
  date timestamptz not null,
  recurring_id text,
  status text not null default 'posted',
  credit_card_id text,
  purchase_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id),
  foreign key (user_id, account_id)
    references public.accounts(user_id, id),
  foreign key (user_id, to_account_id)
    references public.accounts(user_id, id),
  foreign key (user_id, category_id)
    references public.categories(user_id, id),
  foreign key (user_id, subcategory_id)
    references public.subcategories(user_id, id)
);

create table if not exists public.recurring_rules (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  account_id text not null,
  category_id text,
  type text not null,
  amount integer not null check (amount >= 0),
  description text not null default '',
  frequency text not null default 'monthly',
  interval integer not null default 1 check (interval > 0),
  start_date timestamptz not null,
  end_date timestamptz,
  next_due_date timestamptz not null,
  auto_create boolean not null default true,
  paused boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id),
  foreign key (user_id, account_id) references public.accounts(user_id, id),
  foreign key (user_id, category_id) references public.categories(user_id, id)
);

create table if not exists public.budgets (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  category_id text not null,
  month text not null,
  limit_amount integer not null check (limit_amount >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id),
  foreign key (user_id, category_id) references public.categories(user_id, id)
);

create table if not exists public.goals (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  target_amount integer not null check (target_amount >= 0),
  saved_amount integer not null default 0 check (saved_amount >= 0),
  deadline timestamptz,
  color bigint not null default 0,
  completed boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id)
);

create table if not exists public.goal_contributions (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  goal_id text not null,
  amount integer not null check (amount >= 0),
  note text not null default '',
  date timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id),
  foreign key (user_id, goal_id) references public.goals(user_id, id)
);

create index if not exists accounts_user_updated_idx on public.accounts(user_id, updated_at);
create index if not exists categories_user_updated_idx on public.categories(user_id, updated_at);
create index if not exists subcategories_user_updated_idx on public.subcategories(user_id, updated_at);
create index if not exists transactions_user_updated_idx on public.transactions(user_id, updated_at);
create index if not exists recurring_user_updated_idx on public.recurring_rules(user_id, updated_at);
create index if not exists budgets_user_updated_idx on public.budgets(user_id, updated_at);
create index if not exists goals_user_updated_idx on public.goals(user_id, updated_at);
create index if not exists contributions_user_updated_idx on public.goal_contributions(user_id, updated_at);

do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'accounts', 'categories', 'subcategories', 'transactions',
    'recurring_rules', 'budgets', 'goals', 'goal_contributions'
  ] loop
    execute format('alter table public.%I enable row level security', table_name);
    execute format('grant select, insert, update on public.%I to authenticated', table_name);
    execute format(
      'create policy %I on public.%I for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id)',
      table_name || '_owner_only', table_name
    );
  end loop;
end;
$$;

-- Ignore stale or equal-timestamp upserts so a delayed device cannot replace
-- a newer server row. Soft deletes remain normal timestamped updates.
create or replace function public.reject_stale_sync_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.updated_at <= old.updated_at then
    return null;
  end if;
  return new;
end;
$$;

-- Broadcast only an invalidation hint; clients fetch rows through RLS.
create or replace function public.broadcast_sync_invalidation()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  changed_row record;
begin
  if tg_op = 'DELETE' then
    changed_row := old;
  else
    changed_row := new;
  end if;

  perform realtime.send(
    jsonb_build_object('table', tg_table_name, 'id', changed_row.id),
    'sync_changed',
    'user:' || changed_row.user_id::text,
    true
  );

  if tg_op = 'DELETE' then return old; end if;
  return new;
end;
$$;

do $$
declare
  table_name text;
begin
  foreach table_name in array array[
    'accounts', 'categories', 'subcategories', 'transactions',
    'recurring_rules', 'budgets', 'goals', 'goal_contributions'
  ] loop
    execute format(
      'create trigger %I before update on public.%I for each row execute function public.reject_stale_sync_update()',
      table_name || '_reject_stale', table_name
    );
    execute format(
      'create trigger %I after insert or delete on public.%I for each row execute function public.broadcast_sync_invalidation()',
      table_name || '_broadcast_insert_delete', table_name
    );
    execute format(
      'create trigger %I after update on public.%I for each row when (old.updated_at is distinct from new.updated_at) execute function public.broadcast_sync_invalidation()',
      table_name || '_broadcast_update', table_name
    );
  end loop;
end;
$$;

create policy "authenticated users receive only their sync hints"
on realtime.messages for select to authenticated
using ((select realtime.topic()) = 'user:' || (select auth.uid())::text);
