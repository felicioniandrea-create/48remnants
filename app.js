import { showMap, setSigns, travelInfo, placeName } from './map.js?v=75';

const URL_BASE = 'https://ppdxhhvweprekbiveihj.supabase.co';
const KEY = 'sb_publishable_iaIwpWenob6mswvu_JWDsw_PuSEZkK2'; // chiave pubblica, pensata per il browser
const LOGIN_DAYS = 30; // lo stesso limite è controllato anche dal database

const view = document.getElementById('view');
const errorBox = document.getElementById('error');
const mapBox = document.getElementById('map');
let signsFor = null; // campagna di cui abbiamo già i segni da lontano

function read(key) {
  try { return JSON.parse(localStorage.getItem(key)); } catch { return null; }
}
function write(key, value) {
  try {
    if (value) localStorage.setItem(key, JSON.stringify(value));
    else localStorage.removeItem(key);
  } catch { /* memoria non disponibile */ }
}

let session = read('remnants') || {};   // { code, table }: campagna aperta; table = token del device condiviso
let auth = read('remnants-auth');       // accesso del giocatore
let campaign = null;
let myCampaigns = null;
// L'email in attesa del codice resta salvata: sul telefono si cambia app per leggerla.
let pendingEmail = read('remnants-pending') || '';
let nickname = null;
// Cosa si stava facendo prima di accesso o nickname: { type: 'join' | 'create', value }.
let intent = read('remnants-intent');
let page = pendingEmail && !auth ? 'code' : 'home';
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
  auth = null; myCampaigns = null; nickname = null; saveAuth();
}
function setIntent(next) {
  intent = next; write('remnants-intent', next);
}
function setPending(email) {
  pendingEmail = email; write('remnants-pending', email);
}

let refreshing = null;
async function token() {
  // Un'altra scheda può aver già rinnovato l'accesso: vale sempre quello salvato.
  auth = read('remnants-auth') ?? auth;
  if (!auth) return null;
  if (Date.now() - auth.loginAt > LOGIN_DAYS * 864e5) { clearAuth(); return null; }
  if (auth.expires - Date.now() < 60000) {
    refreshing ??= request('/auth/v1/token?grant_type=refresh_token', { refresh_token: auth.refresh })
      .then((data) => setAuth(data, auth.loginAt))
      .catch((e) => {
        // Si esce solo se il server rifiuta davvero l'accesso, non per troppe richieste o guasti.
        if ([400, 401, 403].includes(e.status)) clearAuth(); else throw e;
      })
      .finally(() => { refreshing = null; });
    await refreshing;
  }
  return auth?.access ?? null;
}

// Il device condiviso legge la campagna senza accesso: è neutro anche sul telefono di un giocatore.
const TABLE_READS = ['get_campaign', 'get_map_signs', 'get_diary'];
const rpc = async (name, args = {}) => request(`/rest/v1/rpc/${name}`, args,
  session.table && TABLE_READS.includes(name) ? null : await token());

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
  session = {}; save(); setPending(''); page = 'home';
}

// ---------- Interfaccia ----------

async function run(action) {
  errorBox.hidden = true;
  try { await action(); } catch (e) { showError(e instanceof TypeError ? 'Connessione assente. Riprova.' : e.message); }
}
function showError(message) {
  errorBox.textContent = message;
  errorBox.hidden = !message;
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

// Senza azioni possibili il ⋯ resta, disabilitato, così le righe restano allineate.
function moreMenu(id, items) {
  const actions = items.filter(Boolean);
  if (!actions.length) {
    const off = el('button', { type: 'button', className: 'icon-button more-off', textContent: '\u22EF', disabled: true });
    off.setAttribute('aria-label', 'Nessuna azione disponibile');
    return off;
  }
  const summary = el('summary', { className: 'icon-button', textContent: '\u22EF' });
  summary.setAttribute('aria-label', 'Altre opzioni');
  const menu = el('details', { className: 'menu', open: openMenu === id }, summary,
    el('div', {}, ...actions));
  menu.ontoggle = () => {
    if (!menu.isConnected) return;
    if (menu.open) openMenu = id; else if (openMenu === id) openMenu = null;
  };
  return menu;
}
const menuItem = (text, onclick, extra = '') =>
  button(text, () => { closeMenu(); onclick(); }, `dropdown-item ${extra}`);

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

let touching = null; // registrazione dell'ultimo accesso in corso
async function loadMine() {
  await touching;
  myCampaigns = null;
  if (!(await token())) return;
  nickname = (await rpc('get_profile')).nickname;
  myCampaigns = await rpc('list_my_campaigns');
}

function go(next) {
  page = next; errorBox.hidden = true; show();
}

async function goHome() {
  session = {}; campaign = null; myCampaigns = null; diaryOpen = false; save(); setIntent(null); go('home');
}

async function goProfile() {
  if (campaign) { page = 'profile'; show(); } else { session = {}; save(); setIntent(null); go('profile'); }
  await run(async () => { await loadMine(); if (page === 'profile') show(); });
}

function enter(data, table = false) {
  campaign = data; page = 'home';
  const tab = session.code === data.code ? session.tab : undefined;
  session = { code: data.code, table, tab }; save(); setIntent(null); show();
  if (auth && !table) touching = rpc('touch_campaign', { p_code: data.code }).catch(() => {});
}

// Entrare o creare richiede, nell'ordine, accesso e nickname; poi riprende da qui.
async function proceed(next = intent) {
  setIntent(next);
  if (!(await token())) return go('login');
  if (!next) return goHome();
  nickname ??= (await rpc('get_profile')).nickname;
  if (!nickname) return go('nickname');
  if (next.type !== 'create') return entering(async () => enter(await rpc('join_campaign', { p_code: next.value })));
  const tutorial = await askStart('Vuoi giocare il Risveglio?', '', 'Crea');
  if (tutorial === null) return goHome();
  await entering(async () => enter(await rpc('create_campaign', { p_name: next.value, p_tutorial: tutorial })));
}

const entering = (action) => withLoading(action, { atLeast: 3000, message: 'Entrando nella campagna...' });

// Il focus va sulla finestra e non sul primo comando, che si aprirebbe con il bordo intorno.
function openQuietly(dialog) {
  dialog.tabIndex = -1;
  dialog.showModal();
  dialog.focus();
}

// Da dove parte la partita: true dal Risveglio, false dall'Hub, null se si annulla.
function askStart(title, warning, label) {
  return new Promise((resolve) => {
    const dialog = el('dialog');
    const option = (value, text, checked) => el('label', { className: 'choice' },
      el('input', { type: 'radio', name: 'start', value, checked }), el('span', { textContent: text }));
    dialog.append(el('div', { className: 'stack' },
      el('h2', { textContent: title }),
      warning && el('p', { textContent: warning }),
      el('p', { textContent: 'Partendo dal Risveglio includi il tutorial iniziale del gioco.' }),
      option('R', 'Gioca il Risveglio (con tutorial)', true),
      option('HUB', 'Parti dall’Hub', false),
      dialogActions(dialog, button(label, () => dialog.close(dialog.querySelector('input:checked').value)))));
    dialog.onclose = () => { dialog.remove(); resolve(dialog.returnValue ? dialog.returnValue === 'R' : null); };
    document.body.append(dialog);
    openQuietly(dialog);
  });
}

// Se l'azione ripresa fallisce (es. codice errato) si torna alla home con il messaggio.
async function resumeIntent() {
  try { await proceed(); } catch (e) { await goHome(); throw e; }
}

const join = (code) => proceed({ type: 'join', value: code });
const create = (name) => proceed({ type: 'create', value: name });

async function openTable(code) {
  const token = await rpc('connect_table', { p_code: code });
  document.querySelector('dialog[open]')?.close(); // la finestra coprirebbe la schermata
  await run(() => entering(async () => enter(await rpc('get_campaign', { p_code: code }), token)));
}

// false anche per le sessioni salvate prima che esistesse il token.
const tableConnected = async () => typeof session.table === 'string'
  && rpc('table_connected', { p_code: session.code, p_token: session.table });

async function leaveTable() {
  await rpc('disconnect_table', { p_code: campaign.code, p_token: session.table });
  await goHome();
}

// Riapre la campagna salvata su questo dispositivo.
async function resume() {
  const data = await rpc('get_campaign', { p_code: session.code });
  const allowed = data && (session.table ? await tableConnected() : data.me);
  if (allowed) enter(data, session.table);
  else await goHome();
}

// Regola fissa per le modali: annulla a sinistra, conferma a destra.
const dialogActions = (dialog, confirmButton) => el('div', { className: 'dialog-actions' },
  button('Annulla', () => dialog.close(), 'secondary'), confirmButton);

function confirmDialog(title, text, label, extra) {
  return new Promise((resolve) => {
    const dialog = el('dialog');
    const ok = button(label, () => dialog.close('ok'));
    dialog.append(el('div', { className: 'stack' },
      el('h2', { textContent: title }),
      extra,
      el('p', { textContent: text }),
      dialogActions(dialog, ok)));
    dialog.onclose = () => { dialog.remove(); resolve(dialog.returnValue === 'ok'); };
    document.body.append(dialog);
    openQuietly(dialog);
  });
}

async function remove(code, name) {
  const confirmed = await confirmDialog('Eliminare la campagna?',
    `"${name}" (${code}) sarà eliminata per tutti. Non si può annullare.`, 'Elimina');
  if (!confirmed) return;
  run(async () => {
    await rpc('delete_campaign', { p_code: code });
    await goHome();
  });
}

async function logout() {
  const access = auth?.access;
  if (presence && !presence.token) await rpc('leave_presence', presenceArgs(presence)).catch(() => {});
  presence = null;
  clearAuth(); setPending(''); setIntent(null); session = {}; campaign = null; save(); go('home');
  if (access) await request('/auth/v1/logout?scope=local', {}, access).catch(() => {});
}

// ---------- Schermate ----------

function backButton(action = goHome, label = 'Torna alla home') {
  const b = button('\u2190', action, 'back');
  // Da loggati, il ritorno alla home è una casina.
  if (auth && action === goHome) b.innerHTML = icon('<path d="M3 11l9-8 9 8M5 9.5V21h5v-6h4v6h5V9.5"/>');
  b.setAttribute('aria-label', label);
  return b;
}

const PROFILE_ICON = '<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="12" cy="8" r="4"/><path d="M4 21c0-4.4 3.6-7 8-7s8 2.6 8 7"/></svg>';

// In alto a destra: "Accedi" prima dell'accesso, icona profilo dopo.
function corner() {
  // Durante accesso e nickname niente scorciatoie: si completa il percorso o si torna indietro.
  if (['login', 'code', 'nickname', 'character', 'sheet'].includes(page) || (campaign && session.table)) return null;
  if (!auth) {
    return button('Accedi', () => { setIntent(null); session = {}; campaign = null; save(); go('login'); }, 'corner link');
  }
  if (page === 'profile') return null;
  const b = el('button', { type: 'button', className: 'icon-button corner', innerHTML: PROFILE_ICON, onclick: goProfile });
  b.setAttribute('aria-label', 'Profilo');
  return b;
}

const SCROLL_PATHS = '<path d="M15 12h-5M15 8h-5M19 17V5a2 2 0 00-2-2H4M8 21h12a2 2 0 002-2v-1a1 1 0 00-1-1H11a1 1 0 00-1 1v1a2 2 0 11-4 0V5a2 2 0 10-4 0v2a1 1 0 001 1h3"/>';

function campaignRow(c) {
  const row = el('button', { type: 'button', className: 'row-button', onclick: () => run(() => join(c.code)) });
  row.innerHTML = icon(SCROLL_PATHS);
  const chevron = el('span', { className: 'chevron', innerHTML: icon('<path d="M9 6l6 6-6 6"/>') });
  row.append(
    el('span', { className: 'who' }, el('span', { textContent: c.name }), el('span', { className: 'tag', textContent: c.code })),
    chevron);
  return el('li', {}, row);
}

// Elenco in home: si aggiorna da solo senza ridisegnare i campi già compilati.
const HOME_CAMPAIGNS = 3;
function fillCampaigns(section, failed = false) {
  let content;
  if (failed) {
    content = button('Ricarica l\'elenco', () => loadCampaigns(section), 'secondary');
  } else if (!myCampaigns) {
    content = el('p', { textContent: 'Caricamento…' });
  } else if (!myCampaigns.length) {
    content = el('p', { textContent: 'Non hai ancora nessuna campagna.' });
  } else {
    const list = section.dataset.all ? myCampaigns : myCampaigns.slice(0, HOME_CAMPAIGNS);
    content = el('ul', {}, ...list.map(campaignRow));
  }
  const more = !section.dataset.all && myCampaigns?.length > HOME_CAMPAIGNS
    && button('Vedi tutte', () => go('campaigns'), 'link below');
  section.replaceChildren(...[el('h2', { textContent: 'Le mie campagne' }), content, more].filter(Boolean));
}

function loadCampaigns(section) {
  fillCampaigns(section);
  return run(async () => {
    try { await loadMine(); } catch (e) { fillCampaigns(section, true); throw e; }
    fillCampaigns(section);
  });
}

let listLoading = null; // ultimo caricamento dell'elenco, per la schermata iniziale
function campaignsSection(all = false) {
  const section = el('section');
  if (all) section.dataset.all = 'true';
  if (myCampaigns) fillCampaigns(section);
  else listLoading = loadCampaigns(section);
  return section;
}

// Popup con un solo campo: l'errore resta dentro, il popup si chiude solo se va a buon fine.
function inputDialog(title, label, attrs, submit, onSubmit) {
  const error = el('p', { className: 'dialog-error', role: 'alert' });
  const input = el('input', { required: true, autocomplete: 'off', ...attrs });
  const dialog = el('dialog');
  const f = el('form', {},
    el('h2', { textContent: title }),
    el('label', {}, label, input),
    error,
    dialogActions(dialog, el('button', { textContent: submit })));
  f.onsubmit = async (e) => {
    e.preventDefault();
    try {
      await onSubmit(input.value.trim());
      dialog.close();
    } catch (err) {
      error.textContent = err instanceof TypeError ? 'Connessione assente. Riprova.' : err.message;
    }
  };
  dialog.append(f);
  dialog.onclose = () => dialog.remove();
  document.body.append(dialog);
  dialog.showModal();
}

// Il device condiviso non richiede accesso: il dispositivo ricorda solo il codice.
const openTableDialog = () => inputDialog('Device condiviso', 'Codice della campagna',
  { name: 'code', maxLength: 6 }, 'Apri', openTable);

const openGuestDialog = () => inputDialog('Aggiungi Guest', 'Nome',
  { name: 'who', maxLength: 20 }, 'Aggiungi', async (name) => {
    campaign = await rpc('add_participant', { p_code: campaign.code, p_name: name });
    show();
  });

function guestLink() {
  const b = button('', openGuestDialog, 'link add-guest');
  b.innerHTML = icon('<path d="M12 5v14M5 12h14"/>');
  b.append(el('span', { textContent: 'Aggiungi giocatore Guest' }));
  return b;
}

// Solo in home: a chi appartengono i materiali, e la pagina di dettaglio.
const CONTACT = '48remnants.rpg@gmail.com';
const legalFooter = () => el('footer', { className: 'legal' },
  el('p', { textContent: 'Prototipo non commerciale in fase di test. Alcuni materiali sono segnaposto di terzi, che ne conservano i diritti.' }),
  button('Crediti e diritti', () => { go('credits'); scrollTo(0, 0); }, 'link'));

function creditsPage() {
  const part = (title, ...texts) => [el('h3', { textContent: title }), ...texts.map((t) => el('p', { textContent: t }))];
  return [
    backButton(),
    el('section', { className: 'credits' },
      el('h2', { textContent: 'Crediti e diritti' }),
      ...part('Il progetto', '48 Remnants è un gioco di ruolo in sviluppo. Questa app è un prototipo per prove fra un gruppo ristretto: non è in vendita, non ha pubblicità e non genera guadagni.'),
      ...part('Materiali di terzi',
        'Le immagini dei personaggi sono concept art di FromSoftware, usate come segnaposto temporanei. La mappa è un’immagine di un autore che non siamo riusciti a identificare, qui modificata.',
        'Non ne rivendichiamo la paternità: i diritti restano ai rispettivi titolari. Questo progetto non è affiliato a FromSoftware né approvato da lei. Questi materiali saranno sostituiti prima di un’eventuale pubblicazione.'),
      ...part('Sei l’autore o il titolare di qualcosa che vedi qui?', 'Scrivici: aggiungeremo il credito o rimuoveremo il materiale.'),
      el('p', {}, el('a', { href: `mailto:${CONTACT}`, textContent: CONTACT })),
      ...part('Contenuti originali', 'Nome, regole e testi originali di 48 Remnants: © 2026, tutti i diritti riservati.'),
      ...part('Componenti usati', 'Leaflet (licenza BSD 2-Clause), font Cinzel ed EB Garamond (SIL Open Font License).')),
  ];
}

function home() {
  const joinSection = form('Entra in una campagna', [field('Codice', 'code', { maxLength: 6 })], 'Entra', (v) => join(v.code));
  joinSection.append(button('Vuoi inserire un device condiviso?', openTableDialog, 'link below'));
  return [
    auth && campaignsSection(),
    joinSection,
    form('Crea campagna', [field('Nome della campagna', 'name', { maxLength: 60 })], 'Crea', (v) => create(v.name)),
    legalFooter(),
  ];
}

function campaignsPage() {
  return auth ? [backButton(), campaignsSection(true)] : home();
}

function loginPage() {
  return [
    backButton(),
    form('Accedi', [field('La tua email', 'email', { type: 'email', autocomplete: 'email' })],
      'Inviami il codice', async (v) => {
        await sendCode(v.email);
        setPending(v.email);
        go('code');
      }, 'Ti inviamo un codice: non serve una password.'),
  ];
}

function codePage() {
  return [
    backButton(),
    form('Controlla la posta', [field('Codice ricevuto', 'token', { inputMode: 'numeric', maxLength: 10, autocomplete: 'one-time-code' })],
      'Accedi', async (v) => {
        await verifyCode(pendingEmail, v.token);
        setPending('');
        await resumeIntent();
      }, `Abbiamo inviato un codice a ${pendingEmail}.`),
  ];
}

function nicknameForm(title, submit, onSaved) {
  const section = form(title, [field('Nickname', 'nick', { minLength: 2, maxLength: 20, value: nickname ?? '' })],
    submit, async (v) => {
      nickname = (await rpc('set_nickname', { p_nickname: v.nick })).nickname;
      await onSaved();
    }, 'Vale per tutte le campagne.');
  return section;
}

function nicknamePage() {
  return [backButton(), nicknameForm('Scegli il tuo nickname', 'Conferma', resumeIntent)];
}

function profilePage() {
  if (!auth) return home();
  return [
    campaign ? backButton(() => { page = 'home'; show(); refresh(); }, 'Torna alla campagna') : backButton(),
    nicknameForm('Profilo', 'Salva nickname', async () => {
      show();
      view.querySelector('.saved').textContent = 'Nickname salvato';
    }),
    el('p', { className: 'saved', role: 'status' }),
    el('section', { className: 'stack' },
      el('p', { textContent: auth.email }),
      button('Esci dall\'account', logout, 'secondary')),
  ];
}

// Stesso ⋯ su ogni riga, così l'elenco resta allineato. Nella tendina solo azioni.
// Scheda del personaggio: per ora una pagina vuota, i contenuti arriveranno.
let sheetOf = null; // partecipante di cui si guarda la scheda
function openCharacterSheet(id) { sheetOf = id; go('sheet'); scrollTo(0, 0); }
const characterSheetPage = () => [backButton(leaveChoice, 'Torna ai partecipanti')];

function participantMenu(p) {
  const role = !p.guest && p.id !== campaign.narrator_id && menuItem('Rendi narratore', () => makeNarrator(p));
  const exit = p.id === campaign.me
    ? menuItem('Esci dalla campagna', leaveCampaign, 'danger')
    : campaign.mine && !p.creator && menuItem('Rimuovi dalla campagna', () => removeParticipant(p), 'danger');
  // Il personaggio si sceglie per sé o per un Guest; solo il Creatore può toglierlo.
  const pick = !p.character && (p.id === campaign.me || (p.guest && campaign.me))
    && menuItem(p.guest ? `Scegli il personaggio per ${p.name}` : 'Scegli il personaggio', () => chooseFor(p.id));
  const drop = p.character && campaign.mine && menuItem('Rimuovi personaggio', () => removeCharacter(p), 'danger');
  const sheet = p.character && menuItem('Scheda del personaggio', () => openCharacterSheet(p.id));
  return moreMenu(`p-${p.id}`, [sheet, pick, role, drop, exit]);
}

async function removeCharacter(p) {
  if (await confirmDialog('Rimuovere il personaggio?',
    `${p.character.name} torna disponibile e ${p.id === campaign.me ? 'potrai sceglierne' : `per ${p.name} si potrà sceglierne`} un altro.`, 'Rimuovi')) {
    await changeParticipant('remove_character', p.id);
  }
}

async function changeParticipant(fn, id) {
  await run(async () => {
    campaign = await rpc(fn, { p_code: campaign.code, p_participant: id });
    openMenu = null;
    show();
  });
}

async function makeNarrator(p) {
  if (await confirmDialog('Cambiare narratore?', `${p.name} diventerà il Narratore.`, 'Conferma')) {
    await changeParticipant('set_narrator', p.id);
  }
}

async function removeParticipant(p) {
  if (await confirmDialog('Rimuovere dalla campagna?', `${p.name} non farà più parte della campagna.${p.id === campaign.narrator_id ? ' Il ruolo di Narratore torna a te.' : ''}`, 'Rimuovi')) {
    await changeParticipant('remove_participant', p.id);
  }
}

// Senza altri giocatori con un dispositivo, uscire elimina la campagna.
let leaving = false; // evita che l'aggiornamento automatico segnali l'uscita come una rimozione
async function leaveCampaign() {
  const code = campaign.code;
  await run(async () => {
    const data = await rpc('get_campaign', { p_code: code });
    if (!data?.me) return goHome();
    const me = data.participants.find((p) => p.id === data.me);
    const last = !data.participants.some((p) => p.id !== data.me && !p.guest);
    const notes = last
      ? ['Sei l\'unico giocatore con un dispositivo: uscendo, la campagna sarà eliminata e tutti i suoi dati andranno persi.']
      : [`Lascerai "${data.name}".`,
        me.character && `${me.character.name} non potrà più essere scelto in questa campagna.`,
        data.narrator_id === data.me && 'Il ruolo di Narratore passerà a un altro giocatore a caso.',
        me.creator && 'Il ruolo di Creatore passerà a un altro giocatore.'];
    const confirmed = await confirmDialog(last ? 'Uscire ed eliminare la campagna?' : 'Uscire dalla campagna?',
      notes.filter(Boolean).join(' '), last ? 'Elimina' : 'Esci');
    if (!confirmed) return;
    leaving = true;
    try {
      await rpc('leave_campaign', { p_code: code, p_delete: last });
      await goHome();
    } finally { leaving = false; }
  });
}

// ── Diario ──
let diary = null; // { code, entries }
let diaryOpen = false;
const openEntries = new Set();
const DIARY_KINDS = { luogo: 'Luogo raggiunto', ritrovamento: 'Ritrovamento', bottino: 'Bottino', nodo: 'Nodo scoperto', pista: 'Una nuova pista', personaggio: 'Personaggio' };
const when = new Intl.DateTimeFormat('it-IT', { day: 'numeric', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });

async function loadDiary() {
  const { code } = campaign;
  const entries = await rpc('get_diary', { p_code: code, p_token: session.table || null });
  const changed = diary?.code !== code || JSON.stringify(diary.entries) !== JSON.stringify(entries);
  diary = { code, entries };
  return changed;
}

function diaryRow(e) {
  const head = [el('span', { className: 'hint', textContent: `${when.format(new Date(e.at))} · ${DIARY_KINDS[e.kind]}` }),
    el('strong', { textContent: entryTitle(e) })];
  if (!e.body) return el('li', {}, ...head);
  const details = el('details', { open: openEntries.has(e.id) }, el('summary', {}, ...head), paragraph(e.body));
  details.ontoggle = () => (details.open ? openEntries.add(e.id) : openEntries.delete(e.id));
  return el('li', {}, details);
}

const DIARY_PREVIEW = 5;
const entryTitle = (e) => (e.kind === 'pista' ? 'Un nome che ancora non conoscete' : e.title);

// Il Diario sta in Altro: le ultime voci, poi il resto in una pagina a parte.
function diarySection() {
  const entries = diary?.code === campaign.code ? diary.entries : null;
  const shown = diaryOpen ? entries : entries?.slice(0, DIARY_PREVIEW);
  return el('section', { className: 'stack diary' },
    diaryOpen && button('‹ Altro', () => { diaryOpen = false; show(); scrollTo(0, 0); }, 'link'),
    el('h2', { textContent: 'Diario' }),
    !entries ? paragraph('Carico il Diario…', 'hint')
      : entries.length ? el('ul', {}, ...shown.map(diaryRow))
      : paragraph('Il Diario è ancora vuoto.', 'hint'),
    !diaryOpen && entries?.length > DIARY_PREVIEW && button('Vedi tutti', () => { diaryOpen = true; show(); scrollTo(0, 0); }, 'link all'));
}

function morePage() {
  if (diaryOpen || session.table || !(campaign.mine || isNarrator())) return [diarySection()];
  return [diarySection(), el('hr', { className: 'divider' }), el('section', { className: 'stack' },
    button('Reset dati campagna', resetCampaign, 'secondary'),
    campaign.mine && button('Elimina campagna', () => remove(campaign.code, campaign.name), 'secondary danger'))];
}

// ── Avvisi in tempo reale ──
let seen = {}; // { code, last, ids }
let seenQueue = Promise.resolve();

function notify(e) {
  let box = document.getElementById('news');
  if (!box) {
    box = el('div', { id: 'news' });
    box.setAttribute('aria-live', 'polite');
    document.body.append(box);
  }
  const note = el('button', { type: 'button', className: 'news-toast', onclick: () => note.remove() },
    el('span', { textContent: `${DIARY_KINDS[e.kind]} · nel Diario` }), el('strong', { textContent: entryTitle(e) }));
  // Subito sotto l'header; in viaggio ed esplorazione non c'è, e si resta sotto la ×.
  const header = document.querySelector('header');
  box.style.top = header?.getClientRects().length
    ? `${Math.max(header.getBoundingClientRect().bottom, 0) + 8}px` : '';
  box.append(note);
  while (box.children.length > 3) box.firstChild.remove();
  setTimeout(() => note.remove(), 6000);
}

// La campagna dice solo qual è l'ultima voce: quando cambia si scarica il Diario.
function syncDiary() {
  if (!campaign) { seen = {}; document.getElementById('news')?.remove(); return; }
  if (seen.code === campaign.code && seen.last === campaign.diary_last) return;
  if (seen.code !== campaign.code) seen = { code: campaign.code, ids: null };
  seen.last = campaign.diary_last;
  const state = seen;
  seenQueue = seenQueue.then(async () => {
    if (state !== seen) return;
    const changed = await loadDiary();
    if (state !== seen) return;
    // Alla prima lettura non si avvisa: sono cose già successe.
    if (state.ids) diary.entries.filter((e) => !state.ids.has(e.id)).reverse().forEach(notify);
    state.ids = new Set(diary.entries.map((e) => e.id));
    if (changed && session.tab === 'more') show();
  }).catch(() => { state.last = undefined; });
}

async function resetCampaign() {
  const tutorial = await askStart('Resettare i dati della campagna?',
    'Si perde tutto ciò che è stato scoperto o assegnato. Partecipanti e Narratore restano. Non si può annullare.', 'Resetta');
  if (tutorial === null) return;
  await run(async () => {
    await rpc('reset_campaign', { p_code: campaign.code, p_tutorial: tutorial });
    // Si riparte puliti: pagina ricaricata, direttamente sulla mappa.
    session.tab = 'map';
    save();
    location.reload();
  });
}

// Il device condiviso non è un partecipante: compare in fondo all'elenco.
function tableRow() {
  const action = session.table
    ? menuItem('Scollega il device', () => run(leaveTable))
    : (campaign.me || campaign.mine) && menuItem('Scollega', () => run(async () => {
      campaign = await rpc('disconnect_table', { p_code: campaign.code });
      openMenu = null;
      show();
    }));
  return el('li', {},
    presenceDot(campaign.table_online),
    el('div', { className: 'who' },
      el('span', { textContent: 'Device condiviso' }),
      el('span', { className: 'hint', textContent: 'Solo visualizzazione' })),
    (action || !session.table) && moreMenu('table', [action]));
}

function participantRow(li) {
  if (!li.querySelector('details')) return li;
  li.className = 'tappable';
  li.onclick = (e) => {
    if (e.target.closest('details')) return;
    e.stopPropagation();
    const menu = li.querySelector('details');
    const open = !menu.open;
    closeMenu();
    menu.open = open;
  };
  return li;
}

function lobby() {
  const isTable = session.table;
  const count = campaign.participants.length;

  return [
    el('section', {},
      el('p', { textContent: 'Codice da condividere' }),
      el('div', { className: 'code-row' },
        el('p', { className: 'code', textContent: campaign.code }),
        ...copyButton(campaign.code))),
    el('section', {},
      el('h2', { textContent: `Partecipanti (${count})` }),
      el('ul', {}, ...campaign.participants.map((p) => {
        const li = el('li', {},
          presenceDot(p.online, p.guest),
          el('div', { className: 'who' },
            el('div', { className: 'name-line' },
              el('span', { textContent: p.id === campaign.me && !isTable ? `${p.name} (tu)` : p.name }),
              p.creator && el('span', { className: 'hint', textContent: 'Creatore della campagna' })),
            p.guest && el('span', { className: 'hint', textContent: 'Guest' }),
            p.id === campaign.narrator_id && el('span', { className: 'tag', textContent: 'Narratore' }),
            p.character
              ? el('span', { className: 'character' }, el('span', { className: 'sword', innerHTML: SWORD_ICON }), el('span', { textContent: p.character.name }))
              : el('span', { className: 'character none', textContent: 'Senza personaggio' })),
          !isTable && participantMenu(p));
        return isTable ? li : participantRow(li);
      }),
        campaign.table && tableRow()),
      !isTable && count < 6 && guestLink(),
      campaign.missing > 0 && el('p', { textContent: `${missingLabel(campaign.missing)} per iniziare.` })),
  ];
}

// Sezioni della campagna, dalla barra in basso. Per ora solo la prima ha contenuti.
const icon = (paths) => `<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${paths}</svg>`;
const SWORD_ICON = icon('<path d="M14.5 17.5L3 6V3h3l11.5 11.5M13 19l6-6M16 16l4 4M19 21l2-2"/>');
const TABS = [
  { id: 'players', label: 'Partecipanti', icon: icon('<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20c0-3.6 2.9-6 6.5-6s6.5 2.4 6.5 6M16 4.8a3.5 3.5 0 010 6.4M18 14.4c2.1.8 3.5 2.8 3.5 5.6"/>'), content: lobby },
  { id: 'map', label: 'Mappa', icon: icon('<path d="M9 4L3 6v14l6-2 6 2 6-2V4l-6 2zM9 4v14M15 6v14"/>') },
  { id: 'finds', label: 'Scoperte', icon: icon('<circle cx="12" cy="12" r="9"/><path d="M15.5 8.5l-2 5-5 2 2-5z"/>') },
  { id: 'more', label: 'Altro', icon: icon('<path d="M4 7h16M4 12h16M4 17h16"/>'), content: morePage },
];
const currentTab = () => TABS.find((t) => t.id === session.tab) ?? TABS[0];

// Senza personaggio, Mappa e Scoperte restano chiuse (il server non manda la mappa).
const LOCKABLE = ['map', 'finds'];
const lockedOut = () => !session.table && !!campaign?.participants.some((p) => p.id === campaign.me && !p.character);
const LOCK_ICON = icon('<path d="M7 11V8a5 5 0 0110 0v3M5 11h14v10H5z"/>');
const missingLabel = (n) => (n === 1 ? 'Manca 1 personaggio' : `Mancano ${n} personaggi`);

async function askCharacter() {
  if (await confirmDialog('Scegli il tuo personaggio', 'Mappa e Scoperte si aprono dopo la scelta.', 'Scegli')) chooseFor(campaign.me);
}

function tabBar() {
  return el('nav', { className: 'tabbar', ariaLabel: 'Sezioni della campagna' }, ...TABS.map((t) => {
    const locked = lockedOut() && LOCKABLE.includes(t.id);
    const b = el('button', { type: 'button', innerHTML: t.icon, onclick: () => {
      if (locked) return askCharacter();
      session.tab = t.id; diaryOpen = false; openMenu = null; save(); showError(''); show(); scrollTo(0, 0);
    } });
    b.append(el('span', { textContent: t.label }));
    if (locked) {
      b.append(el('span', { className: 'lock', innerHTML: LOCK_ICON }));
      b.setAttribute('aria-label', `${t.label}, bloccata`);
    }
    if (t === currentTab()) b.setAttribute('aria-current', 'page');
    return b;
  }));
}

function campaignPage() {
  return [
    !session.table && backButton(goHome, 'Torna all\'inizio'),
    ...(currentTab().content?.() ?? []),
    // Il Diario completo si legge senza la barra: si torna con "‹ Altro".
    !(diaryOpen && session.tab === 'more') && tabBar(),
  ];
}

// ---------- Scelta del personaggio ----------

let choosing = null; // partecipante per cui si sta scegliendo
let roster = null; // { key, list }: i 48 con chi li ha presi
let rosterLoading = null;
let slide = 0; // personaggio inquadrato nel carosello
const rosterKey = () => `${campaign.code} ${campaign.participants.map((p) => `${p.id}:${p.character?.code ?? ''}`).join()}`;
// Un solo file per personaggio: il mezzo busto è un ritaglio fatto dal CSS.
const picture = (c) => el('img', { src: `assets/personaggi/${encodeURIComponent(c.image)}`, alt: '', loading: 'lazy', width: 3, height: 4 });
const bust = (img) => el('span', { className: 'bust' }, img);

function chooseFor(id) {
  choosing = id; slide = 0; roster = null; go('character'); scrollTo(0, 0);
}
function leaveChoice() {
  page = 'home'; choosing = null; session.tab = 'players'; save(); showError(''); show(); scrollTo(0, 0);
}

function syncRoster() {
  const key = rosterKey();
  if (roster?.key === key || rosterLoading === key) return;
  rosterLoading = key;
  rpc('list_characters', { p_code: campaign.code })
    .then((list) => { roster = { key, list }; rosterLoading = null; if (page === 'character') show(); })
    .catch((e) => { rosterLoading = null; showError(e.message); });
}

async function pickCharacter(c) {
  const target = campaign.participants.find((p) => p.id === choosing);
  const card = el('div', { className: 'preview' }, picture(c),
    el('strong', { textContent: c.name }), el('span', { className: 'lineage', textContent: c.lineage }));
  const title = target?.guest ? `È il personaggio di ${target.name}?` : 'È il tuo personaggio?';
  if (!(await confirmDialog(title, 'La scelta è definitiva, solo il Creatore della campagna può annullarla.', 'Scegli', card))) return;
  await run(async () => {
    try {
      campaign = await rpc('choose_character', { p_code: campaign.code, p_participant: target.id, p_character: c.code });
    } catch (e) {
      roster = null; // forse l'ha appena preso qualcun altro: si ricarica l'elenco
      syncRoster();
      throw e;
    }
    const portrait = picture(c);
    portrait.loading = 'eager';
    await portrait.decode().catch(() => {});
    // Si torna ai partecipanti solo quando la schermata ha finito di comparire, sotto di essa.
    await withLoading(async () => {
      await new Promise((resolve) => setTimeout(resolve, 400));
      leaveChoice();
    }, { atLeast: 3000, message: `${c.name}, il tuo viaggio ha inizio...`, portrait: bust(portrait) });
  });
}

const taken = (c) => (c.taken_by ? `Scelto da ${c.taken_by}` : c.gone ? 'Non disponibile' : '');
const description = (c) => [el('strong', { textContent: c.name }), el('span', { className: 'lineage', textContent: c.lineage }),
  el('span', { className: 'tagline', textContent: c.tagline }), taken(c) && el('span', { className: 'taken', textContent: taken(c) })];

function grid(list) {
  return el('div', { className: 'roster-grid' }, ...list.map((c) => {
    const b = el('button', { type: 'button', className: 'character-card', onclick: () => pickCharacter(c), disabled: !!taken(c) },
      // In griglia niente stirpe.
      bust(picture(c)), ...description(c).filter((part) => part && !part.classList.contains('lineage')));
    return b;
  }));
}

function carousel(list) {
  const track = el('div', { className: 'carousel' }, ...list.map((c) => el('div', { className: taken(c) ? 'slide unavailable' : 'slide' },
    picture(c), ...description(c).filter(Boolean),
    !taken(c) && button('Scegli', () => pickCharacter(c)))));
  const count = el('span', { className: 'count' });
  const arrow = (text, label, step) => {
    const b = el('button', { type: 'button', className: 'icon-button', textContent: text,
      onclick: () => track.scrollTo({ left: (slide + step) * track.clientWidth, behavior: 'smooth' }) });
    b.setAttribute('aria-label', label);
    return b;
  };
  const back = arrow('\u2039', 'Precedente', -1);
  const next = arrow('\u203a', 'Successivo', 1);
  const mark = () => {
    count.textContent = `${slide + 1} di ${list.length}`;
    back.disabled = slide <= 0;
    next.disabled = slide >= list.length - 1;
  };
  track.onscroll = () => {
    if (!track.clientWidth) return;
    slide = Math.round(track.scrollLeft / track.clientWidth);
    mark();
  };
  mark();
  // Dopo un aggiornamento si torna sullo stesso personaggio.
  const at = slide;
  requestAnimationFrame(() => { track.scrollLeft = at * track.clientWidth; });
  return el('div', {}, track, el('div', { className: 'carousel-nav' }, back, count, next));
}

function characterPage() {
  const target = campaign.participants.find((p) => p.id === choosing);
  const view = read('remnants-view') === 'carousel' ? 'carousel' : 'grid';
  const option = (id, label) => {
    const b = el('button', { type: 'button', textContent: label, onclick: () => { write('remnants-view', id); show(); } });
    b.setAttribute('aria-pressed', view === id);
    return b;
  };
  return [
    backButton(leaveChoice, 'Torna ai partecipanti'),
    el('section', { className: 'stack choose' },
      el('h2', { textContent: target.guest ? `Scegli per ${target.name}` : 'Scegli il personaggio' }),
      el('div', { className: 'view-bar' }, el('div', { className: 'view-switch' }, option('grid', 'Griglia'), option('carousel', 'Carosello'))),
      roster ? (view === 'grid' ? grid(roster.list) : carousel(roster.list)) : el('p', { textContent: 'Caricamento…' })),
  ];
}

// Presenza: il dispositivo segnala "sono qui" finché ha la campagna aperta sullo schermo.
let presence = null; // { code, token }: campagna in cui questo dispositivo risulta presente
const presenceArgs = (p) => ({ p_code: p.code, p_token: p.token });
async function ping() {
  if (!presence || document.visibilityState !== 'visible') return;
  await rpc('ping_campaign', presenceArgs(presence)).catch(() => {});
}
const pingAndRefresh = () => ping().then(() => { if (presence && page !== 'profile') return refresh(); });

function syncPresence() {
  const next = campaign ? { code: campaign.code, token: session.table || null } : null;
  if (next?.code === presence?.code && next?.token === presence?.token) return;
  if (presence) rpc('leave_presence', presenceArgs(presence)).catch(() => {});
  presence = next;
  if (presence) pingAndRefresh();
}
setInterval(ping, 10000);
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') pingAndRefresh(); });

function presenceDot(online, hidden = false) {
  if (hidden) return el('span', { className: 'dot none', ariaHidden: 'true' }); // i Guest non hanno un dispositivo
  const label = online ? 'Online' : 'Non online';
  const dot = el('span', { className: online ? 'dot online' : 'dot', title: label, ariaLabel: label });
  dot.setAttribute('role', 'img');
  return dot;
}

// Solo il Narratore muove il gruppo; il device condiviso mostra soltanto.
const isNarrator = () => !session.table && !!campaign.me && campaign.me === campaign.narrator_id;
async function moveGroup(from, to) {
  const { turns, region, offPath } = travelInfo(from, to);
  const destination = placeName(to, campaign.visited ?? {});
  if (!(await confirmDialog('Muovere il gruppo?', `Destinazione: ${destination}. ${turnsLabel(turns)}.`, 'Parti'))) return;
  await travelStep('start_travel', { p_from: from, p_to: to, p_turns: turns, p_region: region, p_off_path: offPath });
}

const turnsLabel = (n) => (n === 1 ? '1 turno di viaggio' : `${n} turni di viaggio`);
const travelStep = (fn, args = {}) => run(async () => {
  campaign = await rpc(fn, { p_code: campaign.code, ...args });
  show();
});

// Tre turni al giorno; il conto prosegue da un viaggio all'altro.
const PHASES = ['Mattina', 'Pomeriggio', 'Notte'];
const BOOTS_ICON = icon('<path d="M7 3h6v9l5 2.2c1.3.6 2 1.6 2 2.8v1H7zM7 18v3h4v-1.5h2V21h7v-3M7 7h3M7 10h3"/>');

// Durante il viaggio l'app è bloccata: niente navigazione. Solo il Narratore fa avanzare i turni.
const travelling = () => !!campaign?.travel && !session.table;

function travelPage() {
  const t = campaign.travel;
  const card = (title, text) => el('div', { className: 'card' }, el('h3', { textContent: title }), el('p', { textContent: text }));
  const step = (label, fn, className) => {
    const b = button(label, () => { b.disabled = true; travelStep(fn, { p_turn: t.turn }).finally(() => { b.disabled = false; }); }, className);
    return b;
  };
  const advance = t.turn < t.turns ? 'Prossimo turno' : 'Raggiungi la destinazione';
  let stop = null;
  if (isNarrator() || campaign.mine) {
    stop = el('button', { type: 'button', className: 'icon-button corner', textContent: '×', onclick: async () => {
      if (await confirmDialog('Interrompere il viaggio?', 'Il gruppo resta dove si trova.', 'Interrompi')) await travelStep('cancel_travel');
    } });
    stop.setAttribute('aria-label', 'Interrompi il viaggio');
  }
  return [
    stop,
    el('section', { className: 'stack travel' },
      el('span', { className: 'boots', innerHTML: BOOTS_ICON }),
      el('h2', { textContent: 'Il gruppo è in viaggio' }),
      el('p', {}, 'Vi state muovendo verso ', el('strong', { textContent: placeName(t.to, campaign.visited ?? {}) })),
      el('p', { className: 'turn-count', textContent: `${t.turn} di ${turnsLabel(t.turns)}` }),
      el('p', { className: 'phase', textContent: PHASES[((campaign.clock ?? 0) + t.turn - 1) % PHASES.length] }),
      t.weather && card('Meteo', t.weather), // ai giocatori arriva quando l'incontro è stato pescato
      isNarrator() && t.event && el('div', { className: 'card with-reroll' },
        el('h3', { textContent: 'Incontro' }), el('p', { textContent: t.event }),
        rerollButton('Cambia incontro', () => run(() => withLoading(() => travelStep('reroll_encounter', { p_turn: t.turn })))))),
    isNarrator() && el('div', { className: 'travel-actions' },
      el('div', { className: 'stack' },
        !t.event && step('Pesca un incontro', 'roll_encounter'),
        step(advance, 'next_turn', t.event ? '' : 'secondary'))),
  ];
}

// Dissolvenza lenta all'inizio e alla fine di un viaggio: la schermata cambia mentre il velo è pieno.
let curtain = null; // 'closing' finché il velo non copre tutto, poi 'open'
function drawCurtain(text) {
  document.querySelectorAll('dialog').forEach((d) => d.close());
  const veil = el('div', { id: 'curtain' }, el('span', { className: 'boots', innerHTML: exploring() || wasPhase === 'explore' ? COMPASS_ICON : BOOTS_ICON }), el('p', { textContent: text }));
  veil.setAttribute('role', 'status');
  document.body.append(veil);
  curtain = 'closing';
  setTimeout(() => { curtain = 'open'; show(); }, 900);
  setTimeout(() => { veil.remove(); curtain = null; }, 2800);
}

// Fase di Esplorazione. La scheda del luogo arriva solo al Narratore.
const exploring = () => !!campaign?.explore && !session.table;
const phaseNow = () => (travelling() ? 'travel' : exploring() ? 'explore' : null);
const COMPASS_ICON = icon('<path d="M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18zM15.5 8.5l-2 5-5 2 2-5z"/>');
let sheet = null; // { key, data }
let sheetLoading = null;
let openPanel = null; // una sola sezione dell'accordion aperta alla volta

async function explore(slot) {
  const name = placeName(slot, campaign.visited ?? {});
  if (!(await confirmDialog('Esplorare il luogo?', name, 'Esplora'))) return;
  await travelStep('start_explore', { p_slot: slot });
}

// Le richieste della scheda partono una alla volta, così le risposte arrivano in ordine.
let sheetQueue = Promise.resolve();
const sheetCall = (fn, args) => {
  const code = campaign.code;
  const result = sheetQueue.then(() => rpc(fn, { p_code: code, ...args }));
  sheetQueue = result.catch(() => {});
  return result;
};

// kind: la sezione dell'accordion dove finisce il risultato di un tiro.
const sheetStep = (fn, args, button, kind) => {
  button.disabled = true;
  const { key } = sheet;
  run(async () => {
    const data = await sheetCall(fn, args);
    if (sheet?.key !== key) return;
    sheet.data = data;
    if (kind) { openPanel = kind; findOpen = kind === 'ritrovamenti'; toast = null; }
    if (kind === 'incontri' && sheetTab === 'racconto') toast = data.rolls[0]?.id ?? null;
    show();
    if (kind && sheetTab === 'gioco') setTimeout(() => view.querySelector('.accordion-item.open')?.scrollIntoView({ behavior: 'smooth', block: 'center' }), 300);
  }).finally(() => { button.disabled = false; });
};

const PLUS_ICON = icon('<path d="M12 5v14M5 12h14"/>');
const REFRESH_ICON = icon('<path d="M20 11a8 8 0 1 0-2.3 6.3M20 4v7h-7"/>');

// Schermata di caricamento (nuovo tiro, ingresso in campagna); resta almeno un attimo, per non lampeggiare.
async function withLoading(action, { atLeast = 700, message = '', portrait = null } = {}) {
  const veil = el('div', { id: 'loading', className: portrait ? 'portrait' : '' },
    portrait || el('span', { className: 'icon', textContent: '✦' }), portrait && message && el('p', { textContent: message }),
    el('span', { className: 'spinner' }), !portrait && message && el('p', { textContent: message }));
  veil.setAttribute('role', 'status');
  veil.setAttribute('aria-label', message || 'Caricamento');
  document.body.append(veil);
  const shortest = new Promise((resolve) => setTimeout(resolve, atLeast));
  try { await Promise.all([action(), shortest]); } finally {
    veil.classList.add('done');
    setTimeout(() => veil.remove(), 400);
  }
}

function rerollButton(name, onclick) {
  const b = el('button', { type: 'button', className: 'icon-button small reroll', innerHTML: REFRESH_ICON, onclick });
  b.setAttribute('aria-label', name);
  return b;
}

// Ripesca mostrando la schermata di caricamento.
function redraw(fn, args = {}) {
  const { key } = sheet;
  run(() => withLoading(async () => {
    const data = await sheetCall(fn, args);
    if (sheet?.key !== key) return;
    sheet.data = data;
    show();
  }));
}

/* CONTATORE DEI PUNTI SFIDA, tolto per ora (approccio troppo tecnico). Per ripristinarlo: riattivare queste funzioni,
   rimettere la riga del contatore in actionsBar() e gli stili .ps-counter in style.css. La funzione adjust_ps è ancora
   nel database (supabase/24_contatore_ps.sql) e la scheda riceve ancora ps_left.

// Contatore dei PS: cambia subito sullo schermo e si salva da solo a ogni tocco.
const psShown = () => Math.max(0, Math.min(sheet.data.ps_total, sheet.data.ps_left + sheet.pending));
function paintPs(state = sheet.pending ? 'Salvo…' : '') {
  const box = view.querySelector('.ps-counter');
  if (!box) return;
  const left = psShown();
  box.querySelector('strong').textContent = left;
  box.querySelector('[data-step="-1"]').disabled = left <= 0;
  box.querySelector('[data-step="1"]').disabled = left >= sheet.data.ps_total;
  box.querySelector('.save-state').textContent = state;
}
function changePs(delta) {
  const target = sheet;
  target.pending += delta;
  paintPs();
  run(async () => {
    try {
      target.data = await sheetCall('adjust_ps', { p_delta: delta });
    } catch (e) {
      target.pending -= delta;
      if (sheet === target) paintPs('Non salvato');
      throw e;
    }
    target.pending -= delta;
    if (sheet === target) paintPs();
  });
}
function stepButton(s, delta, label, name) {
  const b = el('button', { type: 'button', className: 'icon-button', textContent: label, onclick: () => changePs(delta) });
  b.dataset.step = delta;
  b.setAttribute('aria-label', name);
  b.disabled = delta < 0 ? psShown() <= 0 : psShown() >= s.ps_total;
  return b;
}
function psCounter(s) {
  const state = el('span', { className: 'save-state' });
  state.setAttribute('role', 'status');
  if (sheet.pending) state.textContent = 'Salvo…';
  return el('div', { className: 'ps-counter' },
    el('p', { className: 'ps-label' }, 'Punti Sfida', state),
    stepButton(s, -1, '−', 'Togli un Punto Sfida'),
    el('p', { className: 'ps-value' }, el('strong', { textContent: psShown() }), `/${s.ps_total}`),
    stepButton(s, 1, '+', 'Aggiungi un Punto Sfida'));
}
*/

function actionsBar(s) {
  const quick = (label, onclick) => {
    const b = el('button', { type: 'button', className: 'secondary quick', innerHTML: PLUS_ICON, onclick: () => onclick(b) });
    b.append(label);
    return b;
  };
  // Finché un ritrovamento è in sospeso non si tira: il pulsante lo richiama.
  const find = quick('Ritrovamento', (b) => (s.find.pending ? showFind() : sheetStep('draw_find', {}, b, 'ritrovamenti')));
  find.disabled = !s.find.pending && !s.find.can_draw;
  return el('div', { className: 'travel-actions sheet-actions' },
    rollToast(s) ?? findBox(s),
    el('div', { className: 'action-rows' },
      el('p', { className: 'actions-label', textContent: `Azioni del narratore\nPunti Ritrovamento: ${s.find.left}` }),
      el('div', { className: 'quick-actions' }, quick('Incontro', (b) => sheetStep('roll_landmark_table', { p_kind: 'incontri' }, b, 'incontri')), find)));
}

// Il ritrovamento in sospeso: nome e descrizione breve, mai il testo completo prima della presa.
let findOpen = false;

function showFind() {
  findOpen = true;
  toast = null;
  if (sheetTab === 'gioco') openPanel = 'ritrovamenti';
  show();
  if (sheetTab === 'gioco') setTimeout(() => view.querySelector('.accordion-item.open')?.scrollIntoView({ behavior: 'smooth', block: 'center' }), 300);
}

function findCard(s) {
  const f = s.find.pending;
  const decide = async (b, fn, title, text, label) => {
    if (!(await confirmDialog(title, text, label))) return;
    findOpen = false;
    sheetStep(fn, { p_entry: f.id }, b);
  };
  return el('div', { className: 'find-card' },
    el('div', { className: 'find-head' },
      el('div', {}, el('h4', { textContent: f.name }), paragraph(`${capital(f.rarity)} · costa ${f.cost} ${f.cost === 1 ? 'punto' : 'punti'}`, 'note')),
      s.find.can_reroll && rerollButton('Nuovo tiro', () => redraw('reroll_find', { p_entry: f.id }))),
    paragraph(f.short),
    el('div', { className: 'find-actions' },
      actionButton('Lascia', (b) => decide(b, 'leave_find', 'Lasciare il ritrovamento?', 'Si perde 1 Punto Ritrovamento.', 'Lascia')),
      actionButton('Il gruppo lo prende', (b) => decide(b, 'take_find', 'Prendere il ritrovamento?',
        `${f.name}: il testo completo comparirà a tutti.`, 'Prendi'), { className: '' })));
}

// Leggendo il racconto, il ritrovamento si apre sopra il pannello.
function findBox(s) {
  if (!findOpen || sheetTab !== 'racconto' || !s.find.pending) return null;
  const close = el('button', { type: 'button', className: 'icon-button small', textContent: '×', onclick: (e) => { findOpen = false; e.currentTarget.closest('.roll-toast').remove(); } });
  close.setAttribute('aria-label', 'Chiudi');
  const box = el('div', { className: 'roll-toast' }, el('h3', { textContent: 'Ritrovamento' }), close, findCard(s));
  box.setAttribute('role', 'status');
  return box;
}

const foundEntries = (finds) => (finds ?? []).map((f) => item(f.name, f.body));

// La scheda ha due parti: ciò che si racconta, in ordine, e ciò che si consulta giocando.
let sheetTab = 'racconto';
let toast = null; // tiro fatto mentre si legge: si mostra sopra il pannello, senza cambiare pagina

const capital = (word) => `${word[0].toUpperCase()}${word.slice(1)}`;
const areaLabel = (s, a) => (a.position === s.areas.at(-1)?.position ? `Area ${a.position} · si apre a PS esauriti` : `Area ${a.position}`);
const areaList = (s) => s.areas.map((a) => item(areaLabel(s, a), a.body));

function sheetTabs(s) {
  const parts = {
    racconto: ['Racconto', el('div', { className: 'story' }, item('All’arrivo', s.description), item('Tensione', s.tension),
      el('h3', { textContent: 'Aree' }), ...areaList(s))],
    gioco: ['Gioco', el('div', { className: 'play' },
      paragraph('Quello che consulti mentre il gruppo gioca: aree, mosse, bottino, incontri e ritrovamenti.', 'intro'),
      el('div', { className: 'accordion' }, ...sheetPanels(s)))],
  };
  const bar = el('div', { className: 'sheet-tabs' });
  bar.setAttribute('role', 'tablist');
  const tabs = Object.entries(parts).map(([id, [label, content]]) => {
    const tab = el('button', { type: 'button', textContent: label, onclick: () => {
      sheetTab = id;
      if (id === 'gioco') { toast = null; findOpen = false; view.querySelector('.roll-toast')?.remove(); }
      mark();
      // Cambiando parte si riparte dal suo inizio.
      const top = bar.nextElementSibling.getBoundingClientRect().top + scrollY - bar.offsetHeight - 12;
      if (scrollY > top) scrollTo(0, top);
    } });
    tab.setAttribute('role', 'tab');
    content.setAttribute('role', 'tabpanel');
    return { id, tab, content };
  });
  const mark = () => tabs.forEach(({ id, tab, content }) => {
    tab.setAttribute('aria-selected', id === sheetTab);
    content.hidden = id !== sheetTab;
  });
  mark();
  bar.append(...tabs.map((t) => t.tab));
  return [bar, ...tabs.map((t) => t.content)];
}

function rollToast(s) {
  const r = s.rolls.find((x) => x.id === toast);
  if (!r) return null;
  const close = el('button', { type: 'button', className: 'icon-button small', textContent: '×', onclick: (e) => { toast = null; e.currentTarget.closest('.roll-toast').remove(); } });
  close.setAttribute('aria-label', 'Chiudi');
  const box = el('div', { className: 'roll-toast' },
    el('h3', { textContent: 'Incontro' }), close,
    el('p', { textContent: r.body }),
    rerollButton('Cambia incontro', () => redraw('reroll_landmark_table', { p_roll: r.id })));
  box.setAttribute('role', 'status');
  return box;
}
// Voce di accordion: aprirne una chiude le altre, senza ridisegnare la pagina.
function panel(id, title, ...children) {
  const header = el('button', { type: 'button', className: 'accordion-header', textContent: title });
  const node = el('div', { className: openPanel === id ? 'accordion-item open' : 'accordion-item' },
    el('h3', {}, header),
    el('div', { className: 'accordion-collapse' }, el('div', {}, el('div', { className: 'accordion-body' }, ...children))));
  header.setAttribute('aria-expanded', openPanel === id);
  header.onclick = () => {
    openPanel = openPanel === id ? null : id;
    for (const other of node.parentElement.children) {
      const open = other === node && openPanel === id;
      other.classList.toggle('open', open);
      other.querySelector('.accordion-header').setAttribute('aria-expanded', open);
    }
  };
  return node;
}

const paragraph = (text, className = '') => el('p', { textContent: text, className });
const item = (title, text, extra) => el('div', { className: 'entry' }, title && el('h4', { textContent: title }), paragraph(text), extra);
const actionButton = (label, onclick, { disabled = false, className = 'secondary' } = {}) => {
  const b = button(label, () => onclick(b), className);
  b.disabled = disabled;
  return b;
};

function sheetPanels(s) {
  // Solo un promemoria: i Punti Sfida li conta il Narratore.
  const move = (m) => item(null, m.body,
    paragraph([`${m.cost} PS`, m.unlock_at > 0 && `dopo ${m.unlock_at} PS spesi`].filter(Boolean).join(' · '), 'note'));
  const encounters = () => {
    const rolls = s.rolls.filter((r) => r.kind === 'incontri');
    return panel('incontri', 'Incontri e Complicazioni',
      ...(rolls.length ? rolls.map((r, i) => el('div', { className: 'roll' }, paragraph(r.body, i ? 'old' : 'latest'),
        rerollButton('Cambia incontro', () => redraw('reroll_landmark_table', { p_roll: r.id })))) : [paragraph('Nessun incontro generato.', 'note')]));
  };
  const finds = () => panel('ritrovamenti', 'Ritrovamenti',
    paragraph(`Punti Ritrovamento rimasti: ${s.find.left}`, 'note'),
    s.find.pending ? findCard(s) : paragraph(s.find.can_draw ? 'Nessun ritrovamento in sospeso.' : 'Qui non si può pescare altro.', 'note'),
    s.taken.length > 0 && el('h4', { textContent: 'Presi in questa esplorazione' }), ...foundEntries(s.taken));
  const lastArea = s.areas.at(-1)?.position;
  const isMain = (l) => l.area === null || l.area === lastArea;
  const takeButton = (l) => (l.found ? paragraph('Trovato', 'note')
    : actionButton('Il gruppo lo prende', async (b) => {
      if (!(await confirmDialog('Prendere il bottino?', 'L’esplorazione si chiude e i Punti Ritrovamento avanzati si perdono.', 'Prendi'))) return;
      b.disabled = true;
      await travelStep('take_loot', { p_loot: l.id });
    }, { className: '' }));
  const loot = (l) => item(`${capital(l.type)}${l.area ? ` · area ${l.area}` : ''}`, l.body, takeButton(l));
  // Senza un bottino fisso nella scheda, il principale si pesca al momento e resta salvato nella campagna.
  const drawnLoot = () => {
    if (!s.drawn) {
      return [paragraph('Questo luogo non ha un bottino fisso: si pesca al momento.', 'note'),
        actionButton('Pesca il bottino', () => redraw('draw_main_loot'), { className: '' })];
    }
    const entry = item(`${capital(s.drawn.type)} · area ${lastArea}`, s.drawn.body, takeButton(s.drawn));
    return [s.drawn.found ? entry : el('div', { className: 'roll' }, entry, rerollButton('Cambia bottino', () => redraw('draw_main_loot')))];
  };
  return [
    panel('aree', `Aree (${s.areas.length})`, ...areaList(s)),
    panel('mosse', 'Mosse', el('h4', { textContent: 'Base' }), ...s.moves.filter((m) => !m.special).map(move),
      el('h4', { textContent: 'Speciali del luogo' }), ...s.moves.filter((m) => m.special).map(move)),
    panel('bottino', 'Bottino', ...(s.loot.some(isMain) ? s.loot.filter(isMain).map(loot) : drawnLoot())),
    encounters(),
    finds(),
  ];
}

const sessions = (n) => `Questo sito potrebbe impegnarvi per ${n === 1 ? '1 sessione' : `${n} sessioni`} di gioco.`;

function explorePage() {
  let stop = null;
  if (isNarrator() || campaign.mine) {
    stop = el('button', { type: 'button', className: 'icon-button corner', textContent: '×', onclick: async () => {
      if (await confirmDialog('Interrompere l’esplorazione?', 'Potrete riprenderla in seguito.', 'Interrompi')) await travelStep('cancel_explore');
    } });
    stop.setAttribute('aria-label', 'Interrompi l’esplorazione');
  }
  const name = placeName(campaign.explore, campaign.visited ?? {});
  if (!isNarrator()) {
    return [stop, el('section', { className: 'stack travel' },
      el('span', { className: 'boots', innerHTML: COMPASS_ICON }),
      el('h2', { textContent: 'Il gruppo sta esplorando' }),
      el('p', {}, el('strong', { textContent: name })),
      // Il bottino chiude l'esplorazione: finché si esplora, non è stato preso.
      paragraph('Lo percepite, ma non sapete dov’è', 'sensed'),
      ...(campaign.finds ?? []).map((f) => el('div', { className: 'card' }, el('h3', { textContent: f.name }), paragraph(f.body))))];
  }
  const s = sheet?.data;
  return [
    stop,
    el('section', { className: 'stack sheet' },
      el('h2', { textContent: s?.name || name }),
      ...(s ? [
        paragraph(s.category, 'meta'),
        s.depth && paragraph(sessions(s.depth), 'sessions'),
        paragraph(`Punti Sfida: ${s.ps_total}`, 'ps-total'),
        ...sheetTabs(s),
      ] : [paragraph('Carico la scheda…', 'meta')])),
    s && actionsBar(s),
  ];
}

// Scarica la scheda quando serve al Narratore; fuori dall'esplorazione non ne resta copia.
function syncSheet() {
  if (!exploring() || !isNarrator()) {
    sheet = null;
    if (!exploring()) { openPanel = null; sheetTab = 'racconto'; toast = null; findOpen = false; }
    return;
  }
  const key = `${campaign.code}/${campaign.explore}`;
  if (sheet?.key === key || sheetLoading === key) return;
  sheet = null;
  sheetLoading = key;
  rpc('get_landmark_sheet', { p_code: campaign.code })
    .then((data) => { sheet = { key, data }; show(); }) // con il contatore: { key, data, pending: 0 }
    .catch((e) => showError(e.message))
    .finally(() => { sheetLoading = null; });
}

let wasPhase = null;
let destination = null;
function show() {
  syncDiary();
  if (curtain === 'closing') return;
  // Non al primo caricamento, che ha già la sua schermata, né uscendo dalla campagna.
  if (!curtain && campaign && phaseNow() !== wasPhase && !document.querySelector('#splash, #loading')) {
    drawCurtain(travelling() ? 'Il gruppo si mette in cammino…'
      : exploring() ? 'Il gruppo si addentra…'
      : wasPhase === 'travel' ? (campaign.group === destination ? 'Siete arrivati.' : 'Il viaggio si interrompe.')
      : campaign.looted?.includes(campaign.group) ? 'Il luogo è stato esplorato.' : 'L’esplorazione si interrompe.');
    return;
  }
  syncPresence();
  clearInterval(timer);
  let screen = { home, login: loginPage, code: codePage, nickname: nicknamePage, profile: profilePage, campaigns: campaignsPage, credits: creditsPage }[page];
  const phase = phaseNow();
  const onRoad = phase !== null; // viaggio o esplorazione: schermata bloccata
  if (phase && phase !== wasPhase) { document.querySelectorAll('dialog').forEach((d) => d.close()); showError(''); scrollTo(0, 0); }
  if (!phase && wasPhase && campaign) { session.tab = 'map'; page = 'home'; save(); } // fine o interruzione
  wasPhase = phase;
  if (phase === 'travel') destination = campaign.travel.to;
  syncSheet();
  // La scelta si chiude se non serve più (scelto da un altro dispositivo, o partecipante uscito).
  if (page === 'character' && (!campaign?.me || !campaign.participants.some((p) => p.id === choosing && !p.character))) {
    page = 'home'; choosing = null;
  }
  // La scheda si chiude se il personaggio viene tolto o il partecipante esce.
  if (page === 'sheet' && !campaign?.participants.some((p) => p.id === sheetOf && p.character)) page = 'home';
  const picking = !onRoad && page === 'character';
  const onSheet = !onRoad && page === 'sheet';
  if (campaign && lockedOut() && LOCKABLE.includes(session.tab)) { session.tab = 'players'; save(); }
  const inCampaign = !onRoad && !picking && !onSheet && Boolean(campaign) && page !== 'profile';
  document.body.classList.toggle('choosing', picking || onSheet);
  document.body.classList.toggle('travelling', onRoad);
  document.body.classList.toggle('on-credits', !onRoad && !campaign && page === 'credits');
  document.body.classList.toggle('in-campaign', inCampaign);
  const title = document.getElementById('campaign-title');
  title.textContent = inCampaign ? campaign.name : '';
  title.hidden = !inCampaign;
  if (inCampaign) {
    screen = campaignPage;
    timer = setInterval(refresh, 4000);
  } else if (onRoad) {
    screen = phase === 'travel' ? travelPage : explorePage;
    timer = setInterval(refresh, 4000);
  } else if (picking) {
    screen = characterPage;
    syncRoster();
    timer = setInterval(refresh, 4000);
  } else if (onSheet) {
    screen = characterSheetPage;
    timer = setInterval(refresh, 4000);
  }
  view.replaceChildren(...[onRoad ? null : corner(), ...screen()].filter(Boolean));
  // La mappa sta fuori da #view: così gli aggiornamenti automatici non ne azzerano posizione e zoom.
  const onMap = inCampaign && currentTab().id === 'map';
  document.body.classList.toggle('on-map', onMap);
  if (onMap) {
    showMap(mapBox, campaign.code, {
      top: document.querySelector('header').offsetHeight,
      bottom: innerHeight - view.querySelector('.tabbar').getBoundingClientRect().top,
    }, {
      group: campaign.group ?? 'HUB',
      trail: campaign.trail ?? [],
      visited: campaign.visited ?? {},
      looted: campaign.looted ?? [],
      // Finché manca un personaggio il gruppo non parte e non esplora.
      waiting: campaign.missing > 0 ? `${missingLabel(campaign.missing)}: il gruppo non può ancora muoversi.` : '',
      onMove: isNarrator() && !campaign.missing ? moveGroup : null,
      onExplore: isNarrator() && !campaign.missing ? explore : null,
    });
    if (signsFor !== campaign.code) {
      signsFor = campaign.code;
      rpc('get_map_signs', { p_code: signsFor }).then(setSigns).catch(() => { signsFor = null; });
    }
  } else {
    mapBox.hidden = true;
  }
}

// Aggiorna solo se qualcosa è cambiato, senza cancellare un campo in compilazione.
async function refresh() {
  if (document.hidden || document.activeElement?.tagName === 'INPUT') return;
  const code = session.code;
  // undefined: errore di rete; null: la campagna non esiste più.
  const data = await rpc('get_campaign', { p_code: code }).catch(() => undefined);
  if (data === undefined || session.code !== code || leaving) return;
  if (data === null) {
    await goHome();
    showError('La campagna è stata eliminata.');
    return;
  }
  if (session.table) {
    const connected = await tableConnected().catch(() => undefined);
    if (connected === undefined || session.code !== code) return;
    if (!connected) {
      await goHome();
      showError('Il device condiviso è stato scollegato.');
      return;
    }
  }
  if (!session.table && !data.me && !data.mine) {
    const message = auth ? 'Non fai più parte di questa campagna.' : 'Accesso scaduto: accedi di nuovo.';
    await goHome();
    showError(message);
    return;
  }
  const changed = JSON.stringify(data) !== JSON.stringify(campaign);
  campaign = data;
  if (changed) show();
}

// La schermata iniziale copre la pagina finché i contenuti non sono pronti.
async function whenReady() {
  await listLoading;
  const image = mapBox.hidden ? null : mapBox.querySelector('img.leaflet-image-layer');
  if (image) await image.decode().catch(() => {});
  await document.fonts.ready;
}
function hideSplash() {
  const splash = document.getElementById('splash');
  if (!splash) return;
  splash.classList.add('done');
  setTimeout(() => splash.remove(), 400); // dopo la dissolvenza
}

show();
const started = run(async () => {
  await readLink();
  if (session.code) await resume();
  else if (auth && intent) await resumeIntent(); // es. accesso dal link via email
  else show();
});
// Con la rete lenta non resta bloccata: dopo 8 secondi si apre comunque.
Promise.race([started.then(whenReady), new Promise((resolve) => setTimeout(resolve, 8000))]).finally(hideSplash);
