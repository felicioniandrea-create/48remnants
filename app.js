const API = 'https://ppdxhhvweprekbiveihj.supabase.co/rest/v1/rpc/';
const KEY = 'sb_publishable_iaIwpWenob6mswvu_JWDsw_PuSEZkK2'; // chiave pubblica, pensata per il browser
const TABLE = 'table'; // lo schermo condiviso non è un partecipante

const view = document.getElementById('view');
const errorBox = document.getElementById('error');
let session = load(); // { code, me }
let campaign = null;
let timer = null;
let drawn = '';

function load() {
  try { return JSON.parse(localStorage.getItem('remnants')) || {}; } catch { return {}; }
}
function save() {
  try { localStorage.setItem('remnants', JSON.stringify(session)); } catch { /* memoria non disponibile */ }
}

async function rpc(name, args) {
  const res = await fetch(API + name, {
    method: 'POST',
    headers: { apikey: KEY, 'Content-Type': 'application/json' },
    body: JSON.stringify(args),
  });
  const data = await res.json().catch(() => null);
  if (!res.ok) throw new Error(data?.code === 'P0001' ? data.message : 'Operazione non riuscita. Riprova.');
  return data;
}

async function run(action) {
  errorBox.hidden = true;
  try { await action(); } catch (e) {
    errorBox.textContent = e instanceof TypeError ? 'Connessione assente. Riprova.' : e.message;
    errorBox.hidden = false;
  }
}

function el(tag, props = {}, ...children) {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...children.filter(Boolean));
  return node;
}
const button = (text, onclick, className = '') => el('button', { type: 'button', textContent: text, onclick, className });
const field = (label, name, max) =>
  el('label', {}, label, el('input', { name, required: true, maxLength: max, autocomplete: 'off' }));

function form(title, fields, submit, onSubmit) {
  const f = el('form', {}, el('h2', { textContent: title }), ...fields, el('button', { textContent: submit }));
  f.onsubmit = (e) => {
    e.preventDefault();
    const values = Object.fromEntries([...new FormData(f)].map(([k, v]) => [k, v.trim()]));
    if (Object.values(values).every(Boolean)) run(() => onSubmit(values));
  };
  return el('section', {}, f);
}

async function open(code) {
  const data = await rpc('get_campaign', { p_code: code });
  if (!data) throw new Error('Campagna non trovata');
  campaign = data;
  session = { code: data.code, me: session.code === data.code ? session.me : null };
  save();
  show();
}

function leave() {
  session = {}; campaign = null; save(); show();
}

function choose(me) {
  session.me = me; save(); show();
}

function home() {
  return [
    form('Entra in una campagna', [field('Codice', 'code', 6)], 'Entra', (v) => open(v.code)),
    form('Nuova campagna', [field('Nome della campagna', 'name', 60), field('Il tuo nome', 'who', 30)], 'Crea', async (v) => {
      campaign = await rpc('create_campaign', { p_name: v.name, p_facilitator: v.who });
      session = { code: campaign.code, me: campaign.participants[0].id };
      save(); show();
    }),
  ];
}

function pickName() {
  return [
    el('section', { className: 'stack' },
      el('h2', { textContent: 'Chi sei?' }),
      ...campaign.participants.map((p) => button(p.name, () => choose(p.id), 'secondary')),
      button('Schermo condiviso', () => choose(TABLE), 'secondary')),
    campaign.participants.length < 6 && form('Aggiungi partecipante', [field('Nome', 'who', 30)], 'Aggiungi', async (v) => {
      campaign = await rpc('add_participant', { p_code: campaign.code, p_name: v.who });
      choose(campaign.participants.find((p) => p.name === v.who).id);
    }),
    button('Esci dalla campagna', leave, 'secondary'),
  ];
}

function lobby() {
  const me = campaign.participants.find((p) => p.id === session.me);
  const isTable = session.me === TABLE;
  const narrator = campaign.participants.find((p) => p.id === campaign.narrator_id);
  const role = isTable ? 'Schermo condiviso' : `${me.name}: ${me.id === campaign.narrator_id ? 'narratore' : 'giocatore'}`;
  const count = campaign.participants.length;

  return [
    el('section', {},
      el('h2', { textContent: campaign.name }),
      el('p', { textContent: 'Codice da condividere' }),
      el('p', { className: 'code', textContent: campaign.code }),
      el('p', { textContent: role })),
    el('section', {},
      el('h2', { textContent: `Partecipanti (${count})` }),
      el('p', { textContent: narrator ? `Narratore: ${narrator.name}` : 'Narratore non ancora scelto' }),
      el('ul', {}, ...campaign.participants.map((p) => el('li', {},
        el('span', { textContent: p.name + (p.is_facilitator ? ' (facilitatore)' : '') }),
        !isTable && p.id !== campaign.narrator_id && button('Rendi narratore', () => run(async () => {
          campaign = await rpc('set_narrator', { p_code: campaign.code, p_participant: p.id });
          show();
        }), 'secondary')))),
      count < 3 && el('p', { textContent: 'Per giocare servono almeno 3 partecipanti.' })),
    el('section', { className: 'stack' },
      button('Cambia nome', () => choose(null), 'secondary'),
      button('Esci dalla campagna', leave, 'secondary')),
  ];
}

function show() {
  clearInterval(timer);
  let screen = home;
  if (campaign) {
    const known = session.me === TABLE || campaign.participants.some((p) => p.id === session.me);
    screen = known ? lobby : pickName;
    timer = setInterval(refresh, 4000);
  }
  drawn = screen.name + session.me + JSON.stringify(campaign);
  view.replaceChildren(...screen().filter(Boolean));
}

// Aggiorna solo se qualcosa è cambiato, senza cancellare un campo in compilazione.
async function refresh() {
  if (document.hidden || document.activeElement?.tagName === 'INPUT') return;
  const code = session.code;
  const data = await rpc('get_campaign', { p_code: code }).catch(() => null);
  if (!data || session.code !== code) return;
  const changed = JSON.stringify(data) !== JSON.stringify(campaign);
  campaign = data;
  if (changed) show();
}

show();
if (session.code) run(() => open(session.code));
