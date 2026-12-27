-- Il Narratore c'è sempre: alla creazione è il Creatore; se viene rimosso, il ruolo torna a lui.
create or replace function public.create_campaign(p_name text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_user uuid := public.current_owner();
  v_nick text;
  v_code text;
  v_id uuid;
  v_participant uuid;
begin
  select nickname into v_nick from public.profiles where user_id = v_user;
  if v_nick is null then raise exception 'Accedi e scegli un nickname'; end if;
  loop
    select string_agg(substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1), '')
      into v_code from generate_series(1, 6);
    exit when not exists (select 1 from public.campaigns where code = v_code);
  end loop;
  insert into public.campaigns (code, name, owner_id) values (v_code, trim(p_name), v_user) returning id into v_id;
  insert into public.participants (campaign_id, name, is_facilitator, user_id) values (v_id, v_nick, true, v_user)
    returning id into v_participant;
  update public.campaigns set narrator_id = v_participant where id = v_id;
  return public.get_campaign(v_code);
end $$;

create or replace function public.remove_participant(p_code text, p_participant uuid) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if not coalesce(c.owner_id = public.current_owner(), false) then
    raise exception 'Solo il Creatore della campagna può rimuovere i giocatori';
  end if;
  delete from public.participants
  where id = p_participant and campaign_id = c.id and user_id is distinct from c.owner_id;
  if not found then raise exception 'Giocatore non rimovibile'; end if;
  update public.campaigns set narrator_id =
    (select id from public.participants where campaign_id = c.id and user_id = c.owner_id)
  where id = c.id and narrator_id is null;
  return public.get_campaign(p_code);
end $$;

update public.campaigns c set narrator_id = p.id
from public.participants p
where c.narrator_id is null and p.campaign_id = c.id and p.user_id = c.owner_id;
