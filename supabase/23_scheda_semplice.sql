-- La scheda non mostra la radice; mosse e PS non sono più gestiti dall'app, quindi il bottino non dipende dai PS.
revoke execute on function public.use_move(text, uuid, int) from authenticated;

do $do$
declare
  patch record;
  def text;
begin
  for patch in select * from (values
    ('public.get_landmark_sheet(text)', $a$'depth', l.depth, 'root', r.name,$a$, $b$'depth', l.depth,$b$),
    ('public.take_loot(text,uuid)', $a$if main and cp.ps_left > 0 then raise exception 'Restano Punti Sfida da spendere'; end if;$a$, '')
  ) as t(fn, old, new)
  loop
    def := pg_get_functiondef(patch.fn::regprocedure);
    if position(patch.old in def) = 0 then raise exception 'testo non trovato in %', patch.fn; end if;
    execute replace(def, patch.old, patch.new);
  end loop;
end $do$;
