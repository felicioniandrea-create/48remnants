-- Incontri e ritrovamenti si possono ripescare; a ogni avvio dell'esplorazione i tiri del luogo ripartono da zero.
create function public.reroll_landmark_table(p_code text, p_roll uuid) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
begin
  update public.campaign_rolls cr set entry_id = coalesce((
      select n.id from public.landmark_table_entries o
      join public.landmark_table_entries n on n.landmark_id = o.landmark_id and n.kind = o.kind and n.id <> o.id
      where o.id = cr.entry_id order by random() limit 1), cr.entry_id)
  where cr.id = p_roll and cr.campaign_id = c.id and cr.slot_id = c.explore;
  return public.get_landmark_sheet(p_code);
end $$;

create function public.reroll_encounter(p_code text, p_turn int) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
begin
  if (c.travel->>'turn')::int = p_turn and c.travel->>'event' is not null then
    update public.campaigns set travel = jsonb_set(travel, '{event}', to_jsonb(coalesce((
      select e.body from public.travel_events e
      where e.region = c.travel->>'region' and e.off_path = (c.travel->>'off_path')::boolean and e.body <> c.travel->>'event'
      order by random() limit 1), c.travel->>'event')))
    where id = c.id;
  end if;
  return public.get_campaign(p_code);
end $$;

revoke execute on function public.reroll_landmark_table(text, uuid), public.reroll_encounter(text, int) from public, anon;
grant execute on function public.reroll_landmark_table(text, uuid), public.reroll_encounter(text, int) to authenticated;

do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    ('public.get_landmark_sheet(text)', $a$'kind', e.kind,$a$, $b$'id', cr.id, 'kind', e.kind,$b$),
    ('public.start_explore(text,text)', $a$update public.campaigns set explore = p_slot$a$,
     $b$delete from public.campaign_rolls where campaign_id = c.id and slot_id = p_slot;
  update public.campaigns set explore = p_slot$b$)
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %', patch.fn; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
