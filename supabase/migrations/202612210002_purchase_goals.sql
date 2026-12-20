-- Distinguish a savings goal from saving toward a planned purchase.
alter table public.goals
  add column if not exists goal_type text not null default 'savings';

alter table public.goals
  drop constraint if exists goals_goal_type_check;
alter table public.goals
  add constraint goals_goal_type_check
  check (goal_type in ('savings', 'purchase'));
