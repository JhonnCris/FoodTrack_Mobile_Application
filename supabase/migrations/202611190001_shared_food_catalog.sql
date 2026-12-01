create type public.food_source as enum ('user', 'openfoodfacts', 'usda');

alter table public.foods
  add column created_by uuid references auth.users(id) on delete cascade,
  add column source public.food_source not null default 'user',
  add column external_id text,
  add column is_hidden boolean not null default false;

update public.foods
set created_by = created_by_user_id,
    is_hidden = visibility = 'private';

create unique index foods_source_external_id_unique
  on public.foods(source, external_id);
create index foods_name_lower_idx on public.foods(lower(name));

create or replace function public.sync_food_compatibility_columns()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    if new.created_by is null then
      new.created_by := new.created_by_user_id;
    elsif new.created_by_user_id is null then
      new.created_by_user_id := new.created_by;
    end if;
    if new.visibility = 'private' then
      new.is_hidden := true;
    elsif new.is_hidden then
      new.visibility := 'private';
    end if;
  else
    if new.created_by is distinct from old.created_by
       and new.created_by_user_id is not distinct from old.created_by_user_id then
      new.created_by_user_id := new.created_by;
    elsif new.created_by_user_id is distinct from old.created_by_user_id
       and new.created_by is not distinct from old.created_by then
      new.created_by := new.created_by_user_id;
    elsif new.created_by is distinct from new.created_by_user_id then
      raise exception 'Food creator columns must match';
    end if;

    if new.is_hidden is distinct from old.is_hidden
       and new.visibility is not distinct from old.visibility then
      new.visibility := case when new.is_hidden then 'private' else 'public' end;
    elsif new.visibility is distinct from old.visibility
       and new.is_hidden is not distinct from old.is_hidden then
      new.is_hidden := new.visibility = 'private';
    end if;
  end if;
  return new;
end;
$$;

create trigger foods_sync_compatibility_columns
before insert or update on public.foods
for each row execute function public.sync_food_compatibility_columns();

drop policy if exists "read visible foods" on public.foods;
drop policy if exists "create private foods" on public.foods;
drop policy if exists "manage private foods" on public.foods;
drop policy if exists "delete private foods" on public.foods;

create policy "read shared foods" on public.foods
  for select to authenticated
  using (not is_hidden or created_by = auth.uid());
create policy "insert foods" on public.foods
  for insert to authenticated
  with check (
    (source = 'user' and created_by = auth.uid())
    or (
      source in ('openfoodfacts', 'usda')
      and created_by is null
      and is_hidden = false
    )
  );
create policy "update own foods" on public.foods
  for update to authenticated
  using (created_by = auth.uid())
  with check (created_by = auth.uid());
create policy "delete own foods" on public.foods
  for delete to authenticated
  using (created_by = auth.uid());

create table public.food_reactions (
  user_id uuid not null references auth.users(id) on delete cascade,
  food_id uuid not null references public.foods(id) on delete cascade,
  reaction text not null check (reaction in ('like', 'helpful')),
  created_at timestamptz not null default now(),
  constraint food_reactions_user_food_unique unique (user_id, food_id)
);

create index food_reactions_food_idx on public.food_reactions(food_id);
alter table public.food_reactions enable row level security;
create policy "read food reactions" on public.food_reactions
  for select to anon, authenticated using (true);
create policy "insert own food reactions" on public.food_reactions
  for insert to authenticated with check (user_id = auth.uid());
create policy "update own food reactions" on public.food_reactions
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());
create policy "delete own food reactions" on public.food_reactions
  for delete to authenticated using (user_id = auth.uid());

create or replace function public.search_food_ids(
  p_search text default null,
  p_category text default null,
  p_offset integer default 0,
  p_limit integer default 50
)
returns table(food_id uuid, reaction_count integer)
language plpgsql
stable
security invoker
set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_offset < 0 or p_limit < 1 or p_limit > 500 then
    raise exception 'Food page must use offset >= 0 and limit 1..500';
  end if;

  return query
  select f.id,
         count(r.user_id)::integer as reaction_count
  from public.foods f
  left join public.food_categories c on c.id = f.category_id
  left join public.food_reactions r on r.food_id = f.id
  where (
      nullif(btrim(p_search), '') is null
      or to_tsvector('simple', f.name)
         @@ websearch_to_tsquery('simple', btrim(p_search))
    )
    and (p_category is null or c.display_name = p_category)
  group by f.id, f.is_verified, f.name
  order by f.is_verified desc, count(r.user_id) desc, f.name, f.id
  offset p_offset
  limit p_limit;
end;
$$;
revoke all on function public.search_food_ids(text, text, integer, integer) from public;
grant execute on function public.search_food_ids(text, text, integer, integer) to authenticated;

create view public.food_reaction_counts
with (security_invoker = true)
as
select
  food_id,
  count(*)::integer as reaction_count,
  count(*) filter (where reaction = 'like')::integer as like_count,
  count(*) filter (where reaction = 'helpful')::integer as helpful_count
from public.food_reactions
group by food_id;
grant select on public.food_reactions to anon, authenticated;
grant select on public.food_reaction_counts to anon, authenticated;

create table public.food_reports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  food_id uuid not null references public.foods(id) on delete cascade,
  reason text not null check (char_length(trim(reason)) between 1 and 500),
  created_at timestamptz not null default now()
);
create index food_reports_food_created_idx
  on public.food_reports(food_id, created_at desc);
alter table public.food_reports enable row level security;
create policy "submit own food reports" on public.food_reports
  for insert to authenticated
  with check (user_id = auth.uid());
