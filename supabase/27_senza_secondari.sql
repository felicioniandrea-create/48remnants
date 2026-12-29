-- Ogni luogo ha un solo bottino: tutto il resto passa dai ritrovamenti.
revoke execute on function public.draw_loot(text) from authenticated;
