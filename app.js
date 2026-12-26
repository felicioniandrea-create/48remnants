const URL_BASE = 'https://ppdxhhvweprekbiveihj.supabase.co';
const KEY = 'sb_publishable_iaIwpWenob6mswvu_JWDsw_PuSEZkK2'; // chiave pubblica, pensata per il browser
const TABLE = 'table'; // lo schermo condiviso non è un partecipante
const LOGIN_DAYS = 30; // lo stesso limite è controllato anche dal database

const view = document.getElementById('view');
const errorBox = document.getElementById('error');

function read(key) {
  try { return JSON.parse(localStorage.getItem(key)); } catch { return null; }
}
function write(key, value) {
  try {
    if (value) localStorage.setItem(key, JSON.stringify(value));
    else localStorage.removeItem(key);
  } catch { /* memoria non disponibile */ }
}

let session = read('remnants') || {};   // { code, me }: campagna aperta
let auth = read('remnants-auth');       // accesso di chi crea le campagne
let campaign = null;
let myCampaigns = null;
let pendingEmail = '';                  // email in attesa del codice
let openMenu = null;
let timer = null;

const save = () => write('remnants', session);
const saveAuth = () => write('remnants-auth', auth);

// ---------- Supabase ----------

async function request(path, body, token) {
  const headers = { apikey: KEY, 'Content-Type': 'application/json' };
  if (token) headers.Authorization = `Bearer ${token}`;
  const res = await fetch(URL_BASE + path, { method: 'POST', headers, body: JSON.stringify(body) });
  const data = await res.json().catch(() => null);
  if (!res.ok) {
    const error = new Error(data?.code === 'P0001' ? data.message : 'Operazione non riuscita. Riprova.');
    error.status = res.status;
    throw error;
  }
  return data;
}

function setAuth(data, loginAt = Date.now()) {
  auth = {
    access: data.access_token,
    refresh: data.refresh_token,
    expires: Date.now() + data.expires_in * 1000,
    email: data.user?.email ?? auth?.email ?? '',
    loginAt,
  };
  saveAuth();
}
function clearAuth() {
  auth = null; myCampaigns = null; saveAuth();
}

let refreshing = null;
async function token() {
  if (!auth) return null;
  if (Date.now() - auth.loginAt > LOGIN_DAYS * 864e5) { clearAuth(); return null; }
  if (auth.expires - Date.now() < 60000) {
    refreshing ??= request('/auth/v1/token?grant_type=refresh_token', { refresh_token: auth.refresh })
      .then((data) => setAuth(data, auth.loginAt))
      .catch((e) => { if (e.status >= 400 && e.status < 500) clearAuth(); else throw e; })
      .finally(() => { refreshing = null; });
    await refreshing;
  }
  return auth?.access ?? null;
}

const rpc = async (name, args = {}) => request(`/rest/v1/rpc/${name}`, args, await token());

async function sendCode(email) {
  const back = encodeURIComponent(location.origin + location.pathname);
  try {
    await request(`/auth/v1/otp?redirect_to=${back}`, { email, create_user: true });
  } catch (e) {
    if (e.status === 429) throw new Error('Troppe richieste: aspetta un po\' prima di chiedere un altro codice.');
    throw new Error('Non è stato possibile inviare l\'email a questo indirizzo.');
  }
}

async function verifyCode(email, code) {
  try {
    setAuth(await request('/auth/v1/verify', { type: 'email', email, token: code }));
  } catch {
    throw new Error('Codice non valido o scaduto.');
  }
}

// Se si arriva dal link ricevuto via email, l'accesso è nell'indirizzo della pagina.
async function readLink() {
  const params = new URLSearchParams(location.hash.slice(1));
  if (!params.has('access_token') && !params.has('error')) return;
  history.replaceState(null, '', location.pathname);
  if (params.has('error')) throw new Error('Il link non è valido o è scaduto. Richiedine un altro.');
  const res = await fetch(`${URL_BASE}/auth/v1/user`, {
    headers: { apikey: KEY, Authorization: `Bearer ${params.get('access_token')}` },
  });
  if (!res.ok) throw new Error('Il link non è valido o è scaduto. Richiedine un altro.');
  setAuth({
    access_token: params.get('access_token'),
    refresh_token: params.get('refresh_token'),
    expires_in: Number(params.get('expires_in')),
    user: await res.json(),
  });
  session = {}; save();
}

// ---------- Interfaccia ----------

async function run(action) {
  errorBox.hidden = true;
  try { await action(); } catch (e) { showError(e instanceof TypeError ? 'Connessione assente. Riprova.' : e.message); }
}
function showError(message) {
  errorBox.textContent = message;
  errorBox.hidden = false;
}

function el(tag, props = {}, ...children) {
  const node = Object.assign(document.createElement(tag), props);
  node.append(...children.filter(Boolean));
  return node;
}
const button = (text, onclick, className = '') => el('button', { type: 'button', textContent: text, onclick, className });
const field = (label, name, props = {}) =>
  el('label', {}, label, el('input', { name, required: true, autocomplete: 'off', ...props }));

function form(title, fields, submit, onSubmit, note) {
  const send = el('button', { textContent: submit });
  const f = el('form', {}, el('h2', { textContent: title }), note && el('p', { textContent: note }), ...fields, send);
  f.onsubmit = (e) => {
    e.preventDefault();
    const values = Object.fromEntries([...new FormData(f)].map(([k, v]) => [k, v.trim()]));
    if (!Object.values(values).every(Boolean)) return;
    send.disabled = true; // evita doppi invii
    run(() => onSubmit(values)).finally(() => { send.disabled = false; });
  };
  return el('section', {}, f);
}

function moreMenu(id, items) {
  const summary = el('summary', { className: 'icon-button', textContent: '\u22EF' });
  summary.setAttribute('aria-label', 'Altre opzioni');
  const menu = el('details', { className: 'menu', open: openMenu === id }, summary,
    el('div', {}, ...items.filter(Boolean)));
  menu.ontoggle = () => {
    if (!menu.isConnected) return;
    if (menu.open) openMenu = id; else if (openMenu === id) openMenu = null;
  };
  return menu;
}
const menuItem = (text, onclick, extra = '') =>
  button(text, () => { closeMenu(); onclick(); }, `secondary ${extra}`);

// Chiude il menu toccando fuori o con Esc.
function closeMenu() {
  openMenu = null;
  document.querySelectorAll('details.menu[open]').forEach((m) => { m.open = false; });
}
document.addEventListener('click', (e) => {
  const inside = e.target.closest('details.menu');
  document.querySelectorAll('details.menu[open]').forEach((m) => { if (m !== inside) m.open = false; });
});
document.addEventListener('keydown', (e) => { if (e.key === 'Escape') closeMenu(); });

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

// ---------- Azioni ----------

async function open(code, asOwner = false) {
  const data = await rpc('get_campaign', { p_code: code });
  if (!data) {
    if (session.code === code) await leave(); // campagna salvata ma non più esistente
    throw new Error('Campagna non trovata');
  }
  campaign = data;
  let me = session.code === data.code ? session.me : null;
  if (asOwner && !me) me = data.participants.find((p) => p.is_facilitator)?.id ?? null;
  session = { code: data.code, me };
  save();
  show();
}

async function loadMine() {
  myCampaigns = null;
  if (!(await token())) return;
  myCampaigns = await rpc('list_my_campaigns');
}

async function goHome() {
  session = {}; campaign = null; save(); show();
  await run(async () => { await loadMine(); if (!campaign) show(); });
}
const leave = goHome;

function choose(me) {
  session.me = me; save(); show();
}

function remove(code, name) {
  if (!confirm(`Eliminare la campagna "${name}" (${code}) per tutti? Non si può annullare.`)) return;
  run(async () => {
    await rpc('delete_campaign', { p_code: code });
    await goHome();
  });
}

async function logout() {
  const access = auth?.access;
  clearAuth(); pendingEmail = ''; show();
  if (access) await request('/auth/v1/logout?scope=local', {}, access).catch(() => {});
}

// ---------- Schermate ----------

function loginSection() {
  if (!pendingEmail) {
    return [form('Crea o gestisci campagne', [field('La tua email', 'email', { type: 'email', autocomplete: 'email' })],
      'Inviami il codice', async (v) => {
        await sendCode(v.email);
        pendingEmail = v.email;
        show();
      }, 'Serve solo a chi crea la campagna.')];
  }
  return [
    form('Controlla la posta', [field('Codice ricevuto', 'token', { inputMode: 'numeric', maxLength: 10, autocomplete: 'one-time-code' })],
      'Accedi', async (v) => {
        await verifyCode(pendingEmail, v.token);
        pendingEmail = '';
        await goHome();
      }, `Email inviata a ${pendingEmail}. Se contiene un link invece di un codice, aprilo su questo dispositivo.`),
    el('section', { className: 'stack' }, button('Cambia email', () => { pendingEmail = ''; show(); }, 'secondary')),
  ];
}

function ownerSections() {
  if (!auth) return loginSection();
  return [
    el('section', {},
      el('h2', { textContent: 'Le tue campagne' }),
      !myCampaigns && button('Carica l\'elenco', () => run(async () => { await loadMine(); show(); }), 'secondary'),
      myCampaigns?.length === 0 && el('p', { textContent: 'Non hai ancora creato campagne.' }),
      el('ul', {}, ...(myCampaigns ?? []).map((c) => el('li', {},
        el('button', { type: 'button', className: 'row-button', onclick: () => run(() => open(c.code, true)) },
          el('span', { textContent: c.name }),
          el('span', { className: 'tag', textContent: c.code })),
        moreMenu(c.code, [menuItem('Elimina campagna', () => remove(c.code, c.name), 'danger')]))))),
    form('Nuova campagna', [
      field('Nome della campagna', 'name', { maxLength: 60 }),
      field('Il tuo nome', 'who', { maxLength: 30 }),
    ], 'Crea', async (v) => {
      campaign = await rpc('create_campaign', { p_name: v.name, p_facilitator: v.who });
      session = { code: campaign.code, me: campaign.participants[0].id };
      save(); show();
    }),
    el('section', { className: 'stack' },
      el('p', { textContent: auth.email }),
      button('Esci dall\'account', logout, 'secondary')),
  ];
}

function home() {
  return [
    form('Entra in una campagna', [field('Codice', 'code', { maxLength: 6 })], 'Entra', (v) => open(v.code)),
    ...ownerSections(),
  ];
}

function pickName() {
  return [
    el('section', { className: 'stack' },
      el('h2', { textContent: 'Chi sei?' }),
      ...campaign.participants.map((p) => button(p.name, () => choose(p.id), 'secondary')),
      button('Schermo condiviso', () => choose(TABLE), 'secondary')),
    campaign.participants.length < 6 && form('Aggiungi partecipante', [field('Nome', 'who', { maxLength: 30 })], 'Aggiungi', async (v) => {
      campaign = await rpc('add_participant', { p_code: campaign.code, p_name: v.who });
      choose(campaign.participants.find((p) => p.name === v.who).id);
    }),
    el('section', { className: 'stack' }, button('Esci dalla campagna', leave, 'secondary')),
  ];
}

function lobbyMenu() {
  return moreMenu('lobby', [
    menuItem('Cambia partecipante', () => choose(null)),
    menuItem('Esci dalla campagna', leave),
    campaign.mine && menuItem('Elimina campagna', () => remove(campaign.code, campaign.name), 'danger'),
  ]);
}

function lobby() {
  const isTable = session.me === TABLE;
  const count = campaign.participants.length;

  return [
    el('section', {},
      el('div', { className: 'title-row' },
        el('h2', { textContent: campaign.name }),
        isTable && lobbyMenu()),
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
        p.id === session.me && lobbyMenu()))),
      count < 3 && el('p', { textContent: 'Per giocare servono almeno 3 partecipanti.' })),
    el('section', { className: 'stack' },
      el('button', { type: 'button', textContent: 'Esplora il mondo', disabled: true })),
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
    await leave();
    showError('La campagna è stata eliminata.');
    return;
  }
  const changed = JSON.stringify(data) !== JSON.stringify(campaign);
  campaign = data;
  if (changed) show();
}

show();
run(async () => {
  await readLink();
  if (session.code) await open(session.code);
  else { await loadMine(); show(); }
});
