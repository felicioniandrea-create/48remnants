-- Il meteo è una frase legata alla regione; si può avanzare senza pescare incontri; i giocatori vedono il meteo
-- quando il Narratore ha pescato l'incontro del turno. Le frasi si scrivono nel database, non qui.
delete from public.travel_weather;
alter table public.travel_weather add column region text not null check (region in ('A', 'B', 'C'));

do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    ('public.start_travel(text,text,text,integer,text,boolean)', 'public.travel_weather w order by',
     'public.travel_weather w where w.region = p_region order by'),
    ('public.next_turn(text,integer)', 'public.travel_weather w order by',
     $b$public.travel_weather w where w.region = c.travel->>'region' order by$b$),
    ('public.next_turn(text,integer)', $a$ or c.travel->>'event' is null then$a$, ' then'),
    ('public.get_campaign(text)', $a$then c.travel else c.travel - 'weather' - 'event' end$a$,
     $b$then c.travel when c.travel->>'event' is not null then c.travel - 'event' else c.travel - 'weather' - 'event' end$b$)
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %', patch.fn; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
