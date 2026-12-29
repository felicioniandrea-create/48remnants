-- Un luogo senza bottino fisso ha un bottino principale pescato al momento (reliquia o chiave con la sua radice),
-- salvato nella campagna. I secondari pescati sono oggetti comuni.
alter table public.campaign_points add column loot_id uuid references public.loot (id);

-- Pesca, o ripesca finché non è stato preso.
create function public.draw_main_loot(p_code text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
  cp public.campaign_points;
  v_loot uuid;
begin
  select * into cp from public.campaign_points where campaign_id = c.id and slot_id = c.explore;
  if cp.landmark_id is null then raise exception 'Nessun luogo in esplorazione'; end if;
  if exists (select 1 from public.loot lo where lo.landmark_id = cp.landmark_id and (lo.area_id is null or lo.area_id = (
      select a.id from public.landmark_areas a where a.landmark_id = cp.landmark_id order by a.position desc limit 1))) then
    raise exception 'Questo luogo ha un bottino fisso';
  end if;
  if exists (select 1 from public.campaign_loot x where x.campaign_id = c.id and x.loot_id = cp.loot_id) then
    raise exception 'Il bottino è già stato preso';
  end if;
  select lo.id into v_loot
    from public.landmarks l
    join public.loot_roots lr on lr.root_id = l.root_id
    join public.loot lo on lo.id = lr.loot_id and lo.landmark_id is null and lo.type <> 'comune'
    where l.id = cp.landmark_id
      and not exists (select 1 from public.campaign_loot x where x.campaign_id = c.id and x.loot_id = lo.id)
      -- non quello che ha già, né quello riservato a un altro luogo
      and not exists (select 1 from public.campaign_points o where o.campaign_id = c.id and o.loot_id = lo.id)
    order by random() limit 1;
  if v_loot is null then raise exception 'Non ci sono altri bottini da pescare per questo luogo'; end if;
  update public.campaign_points set loot_id = v_loot where campaign_id = c.id and slot_id = c.explore;
  return public.get_landmark_sheet(p_code);
end $$;
revoke execute on function public.draw_main_loot(text) from public, anon;
grant execute on function public.draw_main_loot(text) to authenticated;

do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    ('public.get_landmark_sheet(text)', $a$'extra', (select$a$,
     $b$'drawn', (select json_build_object('id', lo.id, 'type', lo.type, 'body', lo.body,
                'found', exists (select 1 from public.campaign_loot cl where cl.campaign_id = c.id and cl.loot_id = lo.id))
              from public.loot lo where lo.id = cp.loot_id),
    'extra', (select$b$),
    ('public.get_landmark_sheet(text)', $a$lo.landmark_id is null))$a$, $b$lo.landmark_id is null and cl.loot_id is distinct from cp.loot_id))$b$),
    ('public.take_loot(text,uuid)', $a$id = p_loot and landmark_id = cp.landmark_id;$a$,
     $b$id = p_loot and (landmark_id = cp.landmark_id or id = cp.loot_id);$b$),
    ('public.draw_loot(text)', $a$lo.landmark_id is null$a$, $b$lo.landmark_id is null and lo.type = 'comune'$b$),
    ('public.get_campaign(text)', $a$lo.id = cl.loot_id and lo.landmark_id = cp.landmark_id$a$,
     $b$lo.id = cl.loot_id and (lo.landmark_id = cp.landmark_id or lo.id = cp.loot_id)$b$)
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %', patch.fn; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
