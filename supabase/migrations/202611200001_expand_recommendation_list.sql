create or replace function public.record_recommendation_event(
  p_trigger_type text,
  p_recommendations jsonb
) returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_food_ids jsonb;
begin
  if auth.uid() is null then
    raise exception 'Authentication required';
  end if;
  if p_recommendations is null
    or jsonb_typeof(p_recommendations) is distinct from 'array' then
    raise exception 'Recommendations must be an array of food ids';
  end if;
  if jsonb_array_length(p_recommendations) > 20 then
    raise exception 'At most twenty recommendation food ids are allowed';
  end if;
  if exists (
    select 1
    from jsonb_array_elements(p_recommendations) as item(value)
    where jsonb_typeof(item.value) <> 'object'
      or jsonb_typeof(item.value -> 'food_id') is distinct from 'string'
  ) then
    raise exception 'Each recommendation must contain a food id';
  end if;

  select coalesce(
    jsonb_agg(item.value -> 'food_id' order by item.ordinality),
    '[]'::jsonb
  )
  into v_food_ids
  from jsonb_array_elements(p_recommendations)
    with ordinality as item(value, ordinality);

  insert into public.recommendation_events(
    user_id,
    trigger_type,
    recommendations
  )
  values (
    auth.uid(),
    p_trigger_type,
    v_food_ids
  );
end;
$$;

revoke all on function public.record_recommendation_event(text, jsonb)
  from public, anon;
grant execute on function public.record_recommendation_event(text, jsonb)
  to authenticated;
