-- Solo il partecipante che ha creato la campagna può eliminarla.
create function public.delete_campaign(p_code text, p_participant uuid) returns boolean
language plpgsql security definer set search_path = '' as $$
begin
  delete from public.campaigns c
  where c.code = upper(trim(p_code))
    and exists (select 1 from public.participants p
                where p.id = p_participant and p.campaign_id = c.id and p.is_facilitator);
  if not found then raise exception 'Solo chi ha creato la campagna può eliminarla'; end if;
  return true;
end $$;
revoke execute on function public.delete_campaign(text, uuid) from public;
grant execute on function public.delete_campaign(text, uuid) to anon, authenticated;
