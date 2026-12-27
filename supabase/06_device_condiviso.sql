-- Device condiviso: un solo dispositivo neutro per campagna, di sola visualizzazione.
-- Non è un partecipante: non conta nei 6 e non può essere Narratore.
alter table public.campaigns add column table_token uuid;

create or replace function public.get_campaign(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'code', c.code, 'name', c.name, 'narrator_id', c.narrator_id,
    'table', c.table_token is not null,
    'mine', coalesce(c.owner_id = public.current_owner(), false),
    'me', (select p.id from public.participants p where p.campaign_id = c.id and p.user_id = public.current_owner()),
    'participants', coalesce((
      select json_agg(json_build_object('id', p.id, 'name', p.name, 'guest', p.user_id is null)
                      order by p.created_at, p.id)
      from public.participants p where p.campaign_id = c.id), '[]'::json))
  from public.campaigns c where c.code = upper(trim(p_code));
$$;

-- Basta il codice. Il token resta sul dispositivo e lo identifica.
create function public.connect_table(p_code text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
  v_token uuid;
begin
  select id, table_token into v_id, v_token from public.campaigns where code = upper(trim(p_code)) for update;
  if v_id is null then raise exception 'Campagna non trovata'; end if;
  if v_token is not null then
    raise exception 'C''è già un device condiviso. Un giocatore può scollegarlo dalla campagna.';
  end if;
  update public.campaigns set table_token = gen_random_uuid() where id = v_id returning table_token into v_token;
  return v_token;
end $$;

create function public.table_connected(p_code text, p_token uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.campaigns where code = upper(trim(p_code)) and table_token = p_token);
$$;

-- Lo scollega il device stesso (con il token) oppure un membro della campagna.
create function public.disconnect_table(p_code text, p_token uuid default null) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns;
begin
  select * into c from public.campaigns where code = upper(trim(p_code)) for update;
  if c.id is null then raise exception 'Campagna non trovata'; end if;
  if not (coalesce(c.table_token = p_token, false)
          or coalesce(c.owner_id = public.current_owner(), false)
          or exists (select 1 from public.participants where campaign_id = c.id and user_id = public.current_owner())) then
    raise exception 'Non puoi scollegare il device condiviso';
  end if;
  update public.campaigns set table_token = null where id = c.id;
  return public.get_campaign(p_code);
end $$;

revoke execute on function public.connect_table(text), public.table_connected(text, uuid), public.disconnect_table(text, uuid) from public;
grant execute on function public.connect_table(text), public.table_connected(text, uuid), public.disconnect_table(text, uuid) to anon, authenticated;
