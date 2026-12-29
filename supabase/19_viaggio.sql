-- Fase di Viaggio: turni, meteo e incontri. Meteo e incontri arrivano solo al Narratore.
alter table public.campaigns add column travel jsonb;

-- Contenuti (qui solo segnaposto: quelli veri si scrivono nel database, mai nei file).
create table public.travel_weather (id serial primary key, body text not null);
create table public.travel_events (
  id serial primary key,
  region text not null check (region in ('A', 'B', 'C')),
  off_path boolean not null default false,
  body text not null
);
alter table public.travel_weather enable row level security;
alter table public.travel_events enable row level security;
revoke all on public.travel_weather, public.travel_events from anon, authenticated;

insert into public.travel_weather (body) values
  ('Sereno (segnaposto)'), ('Coperto (segnaposto)'), ('Pioggia leggera (segnaposto)'),
  ('Nebbia (segnaposto)'), ('Vento (segnaposto)');
insert into public.travel_events (region, off_path, body)
  select r, o, format('Incontro di prova %s · regione %s%s (segnaposto)', n, r, case when o then ', fuori sentiero' else '' end)
  from unnest(array['A', 'B', 'C']) r, unnest(array[false, true]) o, generate_series(1, 4) n;

-- La campagna, bloccata, solo se chi chiede è il Narratore.
create function public.narrator_campaign(p_code text) returns public.campaigns
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if not exists (select 1 from public.participants p where p.id = c.narrator_id and p.user_id = public.current_owner()) then
    raise exception 'Solo il Narratore può gestire il viaggio';
  end if;
  return c;
end $$;
revoke execute on function public.narrator_campaign(text) from public, anon, authenticated;

create function public.start_travel(p_code text, p_from text, p_to text, p_turns int, p_region text, p_off_path boolean)
returns json language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
begin
  if c.travel is not null then raise exception 'Il gruppo è già in viaggio'; end if;
  if c.group_point <> p_from then raise exception 'Il gruppo si è già spostato'; end if;
  if p_to <> all (array['C1', 'C2', 'C3']) and not exists (select 1 from public.map_slots where id = p_to) then
    raise exception 'Punto sconosciuto';
  end if;
  if p_turns not between 1 and 12 then raise exception 'Durata non valida'; end if;
  update public.campaigns set travel = jsonb_build_object(
    'from', p_from, 'to', p_to, 'turns', p_turns, 'turn', 1, 'region', p_region, 'off_path', p_off_path,
    'weather', (select w.body from public.travel_weather w order by random() limit 1), 'event', null)
  where id = c.id;
  return public.get_campaign(p_code);
end $$;

create function public.roll_encounter(p_code text, p_turn int) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
begin
  -- Un solo incontro per turno: un doppio tocco non ne pesca un altro.
  if (c.travel->>'turn')::int = p_turn and c.travel->>'event' is null then
    update public.campaigns set travel = jsonb_set(travel, '{event}', to_jsonb(coalesce((
      select e.body from public.travel_events e
      where e.region = c.travel->>'region' and e.off_path = (c.travel->>'off_path')::boolean
      order by random() limit 1), 'Nessun incontro')))
    where id = c.id;
  end if;
  return public.get_campaign(p_code);
end $$;

create function public.next_turn(p_code text, p_turn int) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
begin
  if c.travel is null or (c.travel->>'turn')::int <> p_turn or c.travel->>'event' is null then
    return public.get_campaign(p_code);
  end if;
  if p_turn < (c.travel->>'turns')::int then
    update public.campaigns set travel = travel || jsonb_build_object(
      'turn', p_turn + 1, 'event', null,
      'weather', (select w.body from public.travel_weather w order by random() limit 1))
    where id = c.id;
    return public.get_campaign(p_code);
  end if;
  -- Ultimo turno: si arriva.
  update public.campaigns set travel = null where id = c.id;
  return public.move_group(p_code, c.travel->>'from', c.travel->>'to');
end $$;

create function public.cancel_travel(p_code text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
begin
  update public.campaigns set travel = null where id = c.id;
  return public.get_campaign(p_code);
end $$;

revoke execute on function public.start_travel(text, text, text, int, text, boolean), public.roll_encounter(text, int),
  public.next_turn(text, int), public.cancel_travel(text) from public, anon;
grant execute on function public.start_travel(text, text, text, int, text, boolean), public.roll_encounter(text, int),
  public.next_turn(text, int), public.cancel_travel(text) to authenticated;
-- Ci si sposta solo viaggiando.
revoke execute on function public.move_group(text, text, text) from authenticated;

-- get_campaign porta lo stato del viaggio (meteo e incontro solo al Narratore); il reset lo chiude.
do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    ('public.get_campaign(text)', $a$'trail', c.trail,$a$,
     $b$'trail', c.trail,
    'travel', case when exists (select 1 from public.participants n where n.id = c.narrator_id and n.user_id = public.current_owner())
              then c.travel else c.travel - 'weather' - 'event' end,$b$),
    ('public.reset_campaign(text,boolean)', $a$set tutorial = p_tutorial,$a$, $b$set travel = null, tutorial = p_tutorial,$b$)
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %', patch.fn; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
