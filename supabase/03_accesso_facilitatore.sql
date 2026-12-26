-- Chi crea una campagna accede via email; i giocatori entrano con codice e nome.
alter table public.campaigns add column owner_id uuid references auth.users(id) on delete cascade;
create index campaigns_owner_idx on public.campaigns (owner_id);

-- L'accesso vale 30 giorni dall'ultimo codice o link usato.
create function public.current_owner() returns uuid
language sql stable set search_path = '' as $$
  select case when exists (
    select 1 from jsonb_array_elements(coalesce(auth.jwt()->'amr', '[]'::jsonb)) a
    where a->>'method' <> 'token_refresh'
      and to_timestamp((a->>'timestamp')::bigint) > now() - interval '30 days'
  ) then auth.uid() end;
$$;
revoke execute on function public.current_owner() from public, anon, authenticated;

create or replace function public.get_campaign(p_code text) returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'code', c.code, 'name', c.name, 'narrator_id', c.narrator_id,
    'mine', coalesce(c.owner_id = public.current_owner(), false),
    'participants', coalesce((
      select json_agg(json_build_object('id', p.id, 'name', p.name, 'is_facilitator', p.is_facilitator)
                      order by p.created_at, p.id)
      from public.participants p where p.campaign_id = c.id), '[]'::json))
  from public.campaigns c where c.code = upper(trim(p_code));
$$;

create or replace function public.create_campaign(p_name text, p_facilitator text) returns json
language plpgsql security definer set search_path = '' as $$
declare
  alphabet constant text := 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  v_owner uuid := public.current_owner();
  v_code text;
  v_id uuid;
begin
  if v_owner is null then raise exception 'Accedi con la tua email per creare una campagna'; end if;
  loop
    select string_agg(substr(alphabet, 1 + floor(random() * length(alphabet))::int, 1), '')
      into v_code from generate_series(1, 6);
    exit when not exists (select 1 from public.campaigns where code = v_code);
  end loop;
  insert into public.campaigns (code, name, owner_id) values (v_code, trim(p_name), v_owner) returning id into v_id;
  insert into public.participants (campaign_id, name, is_facilitator)
    values (v_id, trim(p_facilitator), true);
  return public.get_campaign(v_code);
end $$;
revoke execute on function public.create_campaign(text, text) from public, anon;
grant execute on function public.create_campaign(text, text) to authenticated;

create function public.list_my_campaigns() returns json
language plpgsql stable security definer set search_path = '' as $$
declare v_owner uuid := public.current_owner();
begin
  if v_owner is null then raise exception 'Accesso scaduto: accedi di nuovo'; end if;
  return coalesce((select json_agg(json_build_object('code', c.code, 'name', c.name) order by c.created_at desc)
                   from public.campaigns c where c.owner_id = v_owner), '[]'::json);
end $$;

drop function public.delete_campaign(text, uuid);
create function public.delete_campaign(p_code text) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.campaigns c
  where c.code = upper(trim(p_code)) and c.owner_id = public.current_owner();
  if not found then raise exception 'Solo chi ha creato la campagna può eliminarla'; end if;
  return true;
end $$;

revoke execute on function public.list_my_campaigns(), public.delete_campaign(text) from public, anon;
grant execute on function public.list_my_campaigns(), public.delete_campaign(text) to authenticated;
