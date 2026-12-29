-- Il Narratore aggiorna i Punti Sfida rimasti con + e −. Si passa la variazione, così tocchi ravvicinati si sommano.
create function public.adjust_ps(p_code text, p_delta int) returns json
language plpgsql security definer set search_path = '' as $$
declare
  c public.campaigns := public.narrator_campaign(p_code);
begin
  update public.campaign_points set ps_left = greatest(0, least(ps_total, ps_left + p_delta))
  where campaign_id = c.id and slot_id = c.explore;
  return public.get_landmark_sheet(p_code);
end $$;
revoke execute on function public.adjust_ps(text, int) from public, anon;
grant execute on function public.adjust_ps(text, int) to authenticated;
