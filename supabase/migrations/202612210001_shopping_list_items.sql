-- Optional cloud copy for the local-first shopping list.
create table if not exists public.shopping_list_items (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 120),
  quantity text not null default '1' check (length(trim(quantity)) between 1 and 40),
  note text not null default '',
  checked boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (user_id, id)
);

create index if not exists shopping_list_items_user_updated_idx
  on public.shopping_list_items(user_id, updated_at);

alter table public.shopping_list_items enable row level security;
grant select, insert, update on public.shopping_list_items to authenticated;
create policy shopping_list_items_owner_only
on public.shopping_list_items for all to authenticated
using ((select auth.uid()) = user_id)
with check ((select auth.uid()) = user_id);

create trigger shopping_list_items_reject_stale
before update on public.shopping_list_items
for each row execute function public.reject_stale_sync_update();
create trigger shopping_list_items_broadcast_insert_delete
after insert or delete on public.shopping_list_items
for each row execute function public.broadcast_sync_invalidation();
create trigger shopping_list_items_broadcast_update
after update on public.shopping_list_items
for each row when (old.updated_at is distinct from new.updated_at)
execute function public.broadcast_sync_invalidation();
