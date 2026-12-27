-- Creatore della campagna: unico che può rimuovere giocatori (ed eliminare la campagna).
-- Guest (senza dispositivo): non può essere Narratore.
create or replace function public.get_campaign(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'code', c.code, 'name', c.name, 'narrator_id', c.narrator_id,
    'table', c.table_token is not null,
    'mine', coalesce(c.owner_id = public.current_owner(), false),
    'me', (select p.id from public.participants p where p.campaign_id = c.id and p.user_id = public.current_owner()),
    'participants', coalesce((
      select json_agg(json_build_object('id', p.id, 'name', p.name, 'guest', p.user_id is null,
                                        'creator', coalesce(p.user_id = c.owner_id, false))
                      order by p.created_at, p.id)
      from public.participants p where p.campaign_id = c.id), '[]'::json))
  from public.campaigns c where c.code = upper(trim(p_code));
$$;

create or replace function public.set_narrator(p_code text, p_participant uuid) returns json
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select 1 from public.participants where id = p_participant and user_id is null) then
    raise exception 'Un Guest non può essere Narratore';
  end if;
  update public.campaigns c set narrator_id = p_participant
  where c.code = upper(trim(p_code))
    and exists (select 1 from public.participants p where p.id = p_participant and p.campaign_id = c.id)
    and exists (select 1 from public.participants p where p.campaign_id = c.id and p.user_id = public.current_owner());
  if not found then raise exception 'Operazione non consentita'; end if;
  return public.get_campaign(p_code);
end $$;

create function public.remove_participant(p_code text, p_participant uuid) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if not coalesce(c.owner_id = public.current_owner(), false) then
    raise exception 'Solo il Creatore della campagna può rimuovere i giocatori';
  end if;
  -- Il Creatore non può rimuovere se stesso. Se rimuove il Narratore, il ruolo resta libero (FK).
  delete from public.participants
  where id = p_participant and campaign_id = c.id and user_id is distinct from c.owner_id;
  if not found then raise exception 'Giocatore non rimovibile'; end if;
  return public.get_campaign(p_code);
end $$;

revoke execute on function public.remove_participant(text, uuid) from public, anon;
grant execute on function public.remove_participant(text, uuid) to authenticated;
