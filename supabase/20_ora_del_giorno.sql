-- Turni consumati dalla campagna (3 al giorno: mattina, pomeriggio, notte); il Creatore può interrompere il viaggio.
alter table public.campaigns add column clock int not null default 0;

create or replace function public.cancel_travel(p_code text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
  u uuid := public.current_owner();
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if u is null or (c.owner_id is distinct from u
    and not exists (select 1 from public.participants p where p.id = c.narrator_id and p.user_id = u)) then
    raise exception 'Solo il Narratore o il Creatore possono interrompere il viaggio';
  end if;
  update public.campaigns set travel = null where id = c.id;
  return public.get_campaign(p_code);
end $$;

-- Il tempo avanza all'arrivo; il reset riparte dalla prima mattina.
do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    ('public.get_campaign(text)', $a$'trail', c.trail,$a$, $b$'trail', c.trail, 'clock', c.clock,$b$),
    ('public.next_turn(text,integer)', $a$set travel = null where$a$, $b$set travel = null, clock = clock + p_turn where$b$),
    ('public.reset_campaign(text,boolean)', $a$set travel = null,$a$, $b$set travel = null, clock = 0,$b$)
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %', patch.fn; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
