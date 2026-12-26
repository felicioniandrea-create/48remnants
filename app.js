const API = 'https://ppdxhhvweprekbiveihj.supabase.co/rest/v1/rpc/';
const KEY = 'sb_publishable_iaIwpWenob6mswvu_JWDsw_PuSEZkK2'; // chiave pubblica, pensata per il browser
const TABLE = 'table'; // lo schermo condiviso non è un partecipante

const view = document.getElementById('view');
const errorBox = document.getElementById('error');
let session = load(); // { code, me }
let campaign = null;
let timer = null;
let menuOpen = false;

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
  if (!data) {
    if (session.code === code) leave(); // campagna salvata ma non più esistente
    throw new Error('Campagna non trovata');
  }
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

const COPY_ICON = '<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15V6a2 2 0 0 1 2-2h9"/></svg>';

function copyButton(code) {
  const status = el('span', { className: 'status' });
  status.setAttribute('role', 'status');
  const btn = el('button', { type: 'button', className: 'icon-button', innerHTML: COPY_ICON });
  btn.setAttribute('aria-label', 'Copia il codice');
  btn.onclick = () => run(async () => {
    try { await navigator.clipboard.writeText(code); } catch { throw new Error('Copia non riuscita: copia il codice a mano.'); }
    status.textContent = 'Copiato';
    setTimeout(() => { status.textContent = ''; }, 2000);
  });
  return [btn, status];
}

function remove() {
  closeMenu();
  if (!confirm(`Eliminare la campagna "${campaign.name}" (${campaign.code}) per tutti? Non si può annullare.`)) return;
  run(async () => {
    await rpc('delete_campaign', { p_code: campaign.code, p_participant: session.me });
    leave();
  });
}

function moreMenu() {
  const summary = el('summary', { className: 'icon-button', textContent: '\u22EF' });
  summary.setAttribute('aria-label', 'Altre opzioni');
  const menu = el('details', { className: 'menu', open: menuOpen }, summary,
    el('div', {},
      button('Cambia nome', () => { menuOpen = false; choose(null); }, 'secondary'),
      button('Esci dalla campagna', () => { menuOpen = false; leave(); }, 'secondary'),
      campaign.participants.some((p) => p.id === session.me && p.is_facilitator) &&
        button('Elimina campagna', remove, 'secondary danger')));
  menu.ontoggle = () => { if (menu.isConnected) menuOpen = menu.open; };
  return menu;
}

function lobby() {
  const isTable = session.me === TABLE;
  const count = campaign.participants.length;

  return [
    el('section', {},
      el('div', { className: 'title-row' },
        el('h2', { textContent: campaign.name }),
        isTable && moreMenu()),
      isTable && el('p', { textContent: 'Schermo condiviso' }),
      el('p', { textContent: 'Codice da condividere' }),
      el('div', { className: 'code-row' },
        el('p', { className: 'code', textContent: campaign.code }),
        ...copyButton(campaign.code))),
    el('section', {},
      el('h2', { textContent: `Partecipanti (${count})` }),
      el('ul', {}, ...campaign.participants.map((p) => el('li', {},
        el('div', { className: 'who' },
          el('span', { textContent: p.id === session.me ? `${p.name} (tu)` : p.name }),
          p.id === campaign.narrator_id && el('span', { className: 'tag', textContent: 'Narratore' })),
        !isTable && p.id !== campaign.narrator_id && button('Rendi narratore', () => run(async () => {
          campaign = await rpc('set_narrator', { p_code: campaign.code, p_participant: p.id });
          show();
        }), 'secondary'),
        p.id === session.me && moreMenu()))),
      count < 3 && el('p', { textContent: 'Per giocare servono almeno 3 partecipanti.' })),
    el('section', { className: 'stack' },
      el('button', { type: 'button', textContent: 'Esplora il mondo', disabled: true })),
  ];
}

// Chiude il menu toccando fuori o con Esc.
function closeMenu() {
  menuOpen = false;
  document.querySelectorAll('details.menu[open]').forEach((m) => { m.open = false; });
}
document.addEventListener('click', (e) => { if (!e.target.closest('details.menu')) closeMenu(); });
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') closeMenu(); });

function show() {
  clearInterval(timer);
  let screen = home;
  if (campaign) {
    const known = session.me === TABLE || campaign.participants.some((p) => p.id === session.me);
    screen = known ? lobby : pickName;
    timer = setInterval(refresh, 4000);
  }
  view.replaceChildren(...screen().filter(Boolean));
}

// Aggiorna solo se qualcosa è cambiato, senza cancellare un campo in compilazione.
async function refresh() {
  if (document.hidden || document.activeElement?.tagName === 'INPUT') return;
  const code = session.code;
  // undefined: errore di rete; null: la campagna non esiste più.
  const data = await rpc('get_campaign', { p_code: code }).catch(() => undefined);
  if (data === undefined || session.code !== code) return;
  if (data === null) {
    leave();
    errorBox.textContent = 'La campagna è stata eliminata.';
    errorBox.hidden = false;
    return;
  }
  const changed = JSON.stringify(data) !== JSON.stringify(campaign);
  campaign = data;
  if (changed) show();
}

show();
if (session.code) run(() => open(session.code));
