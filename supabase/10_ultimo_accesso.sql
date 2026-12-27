-- Elenco "Le mie campagne" ordinato per ultimo accesso di ciascun utente.
alter table public.participants add column last_opened_at timestamptz;

create function public.touch_campaign(p_code text) returns void
language sql security definer set search_path = '' as $$
  update public.participants p set last_opened_at = now()
  from public.campaigns c
  where c.code = upper(trim(p_code)) and p.campaign_id = c.id and p.user_id = public.current_owner();
$$;

create or replace function public.list_my_campaigns() returns json
language plpgsql stable security definer set search_path = '' as $$
declare v_user uuid := public.current_owner();
begin
  if v_user is null then raise exception 'Accesso scaduto: accedi di nuovo'; end if;
  return coalesce((
    select json_agg(json_build_object('code', c.code, 'name', c.name, 'mine', coalesce(c.owner_id = v_user, false))
                    order by coalesce(p.last_opened_at, p.created_at, c.created_at) desc)
    from public.campaigns c
    left join public.participants p on p.campaign_id = c.id and p.user_id = v_user
    where c.owner_id = v_user or p.id is not null), '[]'::json);
end $$;

revoke execute on function public.touch_campaign(text) from public, anon;
grant execute on function public.touch_campaign(text) to authenticated;
