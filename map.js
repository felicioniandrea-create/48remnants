// Mappa di prova (GAME_DESIGN.md, sezione 13): tutto visibile, spostamento di un tratto alla volta.
// Coordinate in percentuale dell'immagine intera, origine in alto a sinistra.
const L = window.L;
const W = 1426, H = 1103;

const POINTS = {
  R: { type: 'risveglio', name: 'Risveglio', at: [37.5, 60.6] },
  HUB: { type: 'hub', name: 'Hub', at: [41.4, 60.3] },
  L1: { type: 'rovina', name: 'Rovina', at: [38.9, 41.9] },
  L2: { type: 'caverna', name: 'Caverna', at: [54.9, 35.5] },
  L3: { type: 'santuario', name: 'Santuario', at: [51.5, 53.5] },
  L4: { type: 'caverna', name: 'Caverna', at: [33.0, 52.1] },
  L5: { type: 'rovina', name: 'Rovina', at: [28.4, 36.3] },
  L6: { type: 'santuario', name: 'Santuario', at: [36.1, 70.3] },
  L7: { type: 'caverna', name: 'Caverna', at: [50.5, 75.1] },
  L8: { type: 'rovina', name: 'Rovina', at: [65.9, 65.3] },
  C1: { type: 'crocevia', name: 'Crocevia', at: [39.3, 52.1] },
  C2: { type: 'crocevia', name: 'Crocevia', at: [45.6, 42.2] },
  C3: { type: 'crocevia', name: 'Crocevia', at: [43.1, 69.1] },
  RIVA: { type: 'riva', name: 'Riva', at: [54.5, 55.6] },
};

// [da, a, tipo, turni, punti intermedi]
const PATHS = [
  ['HUB', 'C1', 'sentiero', 1, [[40.5, 56.2]]],
  ['C1', 'L1', 'sentiero', 1, [[38.2, 47.1]]],
  ['C1', 'L4', 'difficile', 1, [[36.5, 53.7]]],
  ['L1', 'C2', 'sentiero', 1, [[42.1, 43.5]]],
  ['C2', 'L2', 'difficile', 1, [[48.4, 39.2], [52.0, 38.1]]],
  ['C2', 'L3', 'difficile', 1, [[48.0, 44.9], [50.6, 49.0]]],
  ['L1', 'L5', 'difficile', 2, [[35.1, 39.7], [31.6, 39.2]]],
  ['L4', 'L5', 'difficile', 3, [[31.9, 46.7], [29.3, 42.6]]],
  ['HUB', 'C3', 'sentiero', 1, [[42.9, 64.8]]],
  ['C3', 'L6', 'sentiero', 1, [[39.6, 68.6]]],
  ['C3', 'L7', 'sentiero', 1, [[45.9, 73.0]]],
  ['L7', 'L8', 'difficile', 2, [[56.1, 72.1], [60.3, 68.4]]],
  ['HUB', 'L3', 'senza', 2, [[45.2, 59.4], [48.7, 55.8]]],
  ['L3', 'RIVA', 'senza', 1, []],
  ['RIVA', 'L8', 'sentiero', 1, [[56.1, 56.7], [61.0, 60.6]]],
  ['R', 'HUB', 'sentiero', 1, []],
];

// Nomi e confini provvisori.
const REGIONS = [
  { name: 'A · Selve d\'occidente', color: '#2f8a55', label: [27.0, 60.3],
    edge: [[21.0, 27.2], [36.5, 27.2], [37.5, 47.1], [36.8, 58.0], [33.0, 63.5], [21.0, 65.3]] },
  { name: 'B · Alte valli', color: '#1c78e6', fill: 0.3, label: [48.4, 28.9],
    edge: [[36.5, 27.2], [63.1, 27.2], [61.7, 43.5], [54.7, 48.5], [44.9, 49.4], [37.5, 47.1]] },
  { name: 'C · Piana degli Specchi', color: '#d9701a', fill: 0.3, label: [59.6, 78.0],
    edge: [[21.0, 65.3], [33.0, 63.5], [36.8, 58.0], [37.5, 47.1], [44.9, 49.4], [54.7, 48.5], [61.7, 43.5], [63.1, 27.2], [75.7, 27.2], [75.7, 80.7], [21.0, 80.7]] },
];

// "Da lontano" (GAME_DESIGN.md, sezione 6) di ogni luogo, per id di POINTS. Arriva dal database.
let signs = {};
const NO_SIGN = 'Testo “Da lontano” non ancora scritto.';
// Zoom all'apertura, in livelli oltre la mappa intera (1 = il doppio). La vista è centrata sul gruppo.
const START_ZOOM = 1.4;

const RED = '#a81f33';
const BLACK = '#111'; // ciò che il gruppo non può raggiungere direttamente
const DASH = { sentiero: null, difficile: [9, 6], senza: [0.1, 8] };
const SHAPES = {
  hub: '<path d="M16 2l4 9.5 10 .8-7.6 6.6 2.4 10L16 23.4 7.2 28.9l2.4-10L2 12.3l10-.8z"/>',
  rovina: '<rect x="4" y="4" width="24" height="24"/>',
  santuario: '<path d="M16 3l14 26H2z"/>',
  caverna: '<circle cx="16" cy="16" r="13"/>',
  risveglio: '<path d="M9 4h14l7 12-7 12H9L2 16z"/>',
  crocevia: '<path d="M16 7l9 9-9 9-9-9z"/>',
  riva: '<circle cx="16" cy="16" r="5"/>',
};

const INFO_ICON = '<svg viewBox="0 0 24 24" width="22" height="22" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8h.01"/></svg>';
const latLng = ([x, y]) => [-y / 100 * H, x / 100 * W];
const bounds = [[-H, 0], [0, W]];
const marker = (at, html, className, extra = {}) =>
  L.marker(latLng(at), { icon: L.divIcon({ html, className, iconSize: [0, 0] }), interactive: false, keyboard: false, ...extra });

// Punto a metà di una linea spezzata, dove si scrive il numero di turni.
function middle(points) {
  const lengths = points.slice(1).map((p, i) => Math.hypot((p[0] - points[i][0]) * W, (p[1] - points[i][1]) * H));
  let half = lengths.reduce((a, b) => a + b, 0) / 2;
  let i = 0;
  while (half > lengths[i]) half -= lengths[i++];
  const t = half / lengths[i];
  return [0, 1].map((k) => points[i][k] + (points[i + 1][k] - points[i][k]) * t);
}

// Raggiungibile: ci si arriva dal gruppo senza passare da un luogo o da un crocevia.
// La riva è solo un cambio di tratto, quindi non interrompe il percorso.
function reachableFrom(start) {
  const nodes = new Set([start]);
  const paths = new Set();
  const queue = [start];
  while (queue.length) {
    const from = queue.shift();
    PATHS.forEach(([a, b], i) => {
      if (paths.has(i) || (a !== from && b !== from)) return;
      const to = a === from ? b : a;
      paths.add(i);
      nodes.add(to);
      if (POINTS[to].type === 'riva') queue.push(to);
    });
  }
  return { nodes, paths };
}

// Legenda: stessi simboli e stesse linee della mappa.
function openLegend() {
  const symbol = (type) => `<svg class="key ${type}" viewBox="0 0 32 32" aria-hidden="true">${SHAPES[type]}</svg>`;
  const line = (type) => `<svg class="key" viewBox="0 0 48 32" aria-hidden="true" fill="none" stroke-linecap="round">
    <path d="M3 16h42" stroke="#fff" stroke-width="8"/><path d="M3 16h42" stroke="${RED}" stroke-width="4" stroke-dasharray="${DASH[type]?.join(' ') ?? 'none'}"/></svg>`;
  const group = (title, rows) => `<h3>${title}</h3><ul>${rows.map(([icon, text]) => `<li>${icon}<span>${text}</span></li>`).join('')}</ul>`;
  const dialog = L.DomUtil.create('dialog', 'legend', document.body);
  dialog.setAttribute('aria-labelledby', 'legend-title');
  dialog.tabIndex = -1;
  dialog.innerHTML = `<div class="legend-head"><h2 id="legend-title">Legenda</h2><button type="button" class="icon-button small" aria-label="Chiudi">×</button></div>
    ${group('Luoghi', ['hub', 'risveglio', 'rovina', 'santuario', 'caverna'].map((t) => [symbol(t), t[0].toUpperCase() + t.slice(1)]))}
    ${group('Percorsi', [[line('sentiero'), 'Sentiero'], [line('difficile'), 'Difficile'], [line('senza'), 'Senza percorso'], [symbol('crocevia'), 'Crocevia'], ['<span class="key turn">1</span>', 'Turni di viaggio']])}
    ${group('Segni', Object.entries(MARKS).map(([key, { name }]) => [markIcon(key, 'key badge'), name]))}`;
  dialog.querySelector('button').onclick = () => dialog.close();
  dialog.onclick = (e) => { if (e.target === dialog) dialog.close(); }; // tocco fuori dal riquadro
  dialog.onclose = () => dialog.remove();
  dialog.showModal();
  dialog.focus(); // non sulla ×, che altrimenti si aprirebbe con l'anello di focus intorno
}

let map = null;
let layer = null; // percorsi, punti e gruppo: si ridisegnano quando cambia lo stato
// Cosa si scorge da lontano da ogni punto (GAME_DESIGN.md, sezione 13); in più si scopre ciò che si può raggiungere.
const SEES = {
  R: [], HUB: ['L1', 'L4', 'L6'], L1: ['L2', 'L4', 'L5'], L2: ['L1', 'L3'], L3: ['L2', 'L8'],
  L4: ['L1'], L5: ['L1'], L6: ['L7'], L7: ['L6', 'L8'], L8: ['L3', 'L7'],
};
// Segni accanto ai landmark: visto ma mai visitato, bottino principale trovato.
const MARKS = {
  seen: { name: 'Da esplorare', shape: '<path d="M1.5 8C3.3 5 5.5 3.8 8 3.8S12.7 5 14.5 8c-1.8 3-4 4.2-6.5 4.2S3.3 11 1.5 8z"/><circle cx="8" cy="8" r="1.8"/>' },
  looted: { name: 'Bottino trovato', shape: '<path d="M1.5 8.5l3.3 3.3 6.7-7M8 11l.8.8 6.7-7"/>' },
};
const markIcon = (key, className) => `<span class="${className} ${key}"><svg viewBox="0 0 16 16" aria-hidden="true">${MARKS[key].shape}</svg></span>`;

// Il tratto di strada più breve fra due punti, come elenco di indici di PATHS.
function route(start, end) {
  const queue = [[start, []]];
  const seen = new Set([start]);
  for (const [node, taken] of queue) {
    if (node === end) return taken;
    PATHS.forEach(([a, b], i) => {
      const other = a === node ? b : b === node ? a : null;
      if (!other || seen.has(other)) return;
      seen.add(other);
      queue.push([other, [...taken, i]]);
    });
  }
  return [];
}

const REGION_OF = { R: 'C', HUB: 'C', L1: 'B', L2: 'B', L3: 'C', L4: 'A', L5: 'A', L6: 'C', L7: 'C', L8: 'C', C1: 'C', C2: 'B', C3: 'C' };

// Quanto dura e dove si svolge il viaggio fra due punti vicini. La regione è quella d'arrivo.
export function travelInfo(from, to) {
  const paths = route(from, to).map((i) => PATHS[i]);
  return {
    turns: paths.reduce((sum, p) => sum + p[3], 0),
    region: REGION_OF[to],
    offPath: paths.some((p) => p[2] === 'senza'),
  };
}

// Come si chiama una destinazione: il nome se la si conosce, altrimenti la categoria.
export const placeName = (id, visited) => (POINTS[id].type === 'crocevia' ? 'un crocevia' : visited[id] || POINTS[id].name);

// Ciò che il gruppo ha scoperto finora: da ogni punto in cui è stato, quello che si raggiunge o si scorge,
// con la strada che ci porta. Una volta scoperto resta.
function discovered() {
  const points = new Set();
  const paths = new Set();
  for (const from of [...state.trail, state.group]) {
    const near = reachableFrom(from);
    near.nodes.forEach((id) => points.add(id));
    near.paths.forEach((i) => paths.add(i));
    for (const to of SEES[from] ?? []) {
      for (const i of route(from, to)) {
        paths.add(i);
        points.add(PATHS[i][0]).add(PATHS[i][1]);
      }
    }
  }
  return { points, paths };
}

// Stato della campagna: dove si trova il gruppo, i luoghi già toccati (id → nome) e se chi guarda può muoverlo.
let state = { group: 'HUB', trail: [], visited: {}, looted: [], onMove: null };
let inset = { top: 0, bottom: 0 };
const lines = [];

// Centra il gruppo nello spazio libero fra header e barra, non nello schermo intero.
function centerOnGroup(zoom) {
  const center = map.project(latLng(POINTS[state.group].at), zoom).subtract([0, (inset.top - inset.bottom) / 2]);
  map.setView(map.unproject(center, zoom), zoom);
}
const startView = () => centerOnGroup(map.getMinZoom() + START_ZOOM);

// Cosa mostra il pop-up di un punto; null se toccandolo non si apre nulla.
function popupContent(id, p, reachable) {
  if (p.type === 'riva') return null;
  const here = id === state.group;
  const near = !here && reachable.nodes.has(id);
  const crossroads = p.type === 'crocevia';
  const visited = !crossroads && id in state.visited;
  // Di ciò che si è scoperto, i landmark si aprono sempre; i crocevia solo se ci si può andare.
  if (crossroads && !here && !near) return null;

  const box = L.DomUtil.create('div', `place ${p.type}`);
  // Di un luogo mai toccato si conosce solo la categoria.
  const title = crossroads ? p.name : visited || here ? state.visited[id] || p.name : `${p.name} in lontananza…`;
  box.innerHTML = `<svg viewBox="0 0 32 32" aria-hidden="true">${SHAPES[p.type]}</svg><h3></h3><button type="button" class="icon-button small" aria-label="Chiudi">×</button>`;
  box.querySelector('h3').textContent = title;
  box.querySelector('button').onclick = () => map.closePopup();
  if (!crossroads) L.DomUtil.create('p', '', box).textContent = signs[id] || NO_SIGN;
  const note = (text) => { L.DomUtil.create('p', 'only-narrator', box).textContent = text; };
  if (near && !state.waiting && !state.onMove) note('Solo il Narratore può muovere il gruppo');
  const explorable = here && !crossroads && p.type !== 'hub' && !state.looted.includes(id);
  if (explorable && state.onExplore) {
    const go = L.DomUtil.create('button', 'move', box);
    Object.assign(go, { type: 'button', textContent: 'Esplora' });
    go.onclick = () => { const { onExplore } = state; map.closePopup(); onExplore(id); };
  } else if (explorable && !state.waiting) note('Solo il Narratore può avviare l’esplorazione');
  if (state.waiting && (near || explorable)) note(state.waiting);
  if (near && state.onMove) {
    const move = L.DomUtil.create('button', 'move', box);
    Object.assign(move, { type: 'button', textContent: 'Muovi il gruppo' });
    move.onclick = () => { const { onMove, group } = state; map.closePopup(); onMove(group, id, title); };
  }
  return box;
}

function draw() {
  map.closePopup();
  layer.clearLayers();
  lines.length = 0;
  const reachable = reachableFrom(state.group);
  const known = discovered();
  const options = { interactive: false, lineCap: 'round', lineJoin: 'round' };
  // Si disegnano solo i tratti scoperti.
  const routes = PATHS.map(([from, to, type, turns, via], id) => ({ id, type, turns, points: [POINTS[from].at, ...via, POINTS[to].at] }))
    .filter((r) => known.paths.has(r.id));
  // Prima tutti i bordi bianchi, poi le linee: agli incroci i percorsi non si interrompono.
  const casings = routes.map((r) => L.polyline(r.points.map(latLng), { ...options, color: '#fff' }).addTo(layer));
  // Le linee rosse per ultime, così dove si incrociano restano sopra quelle nere.
  const order = routes.map((r, i) => i).sort((a, b) => reachable.paths.has(routes[a].id) - reachable.paths.has(routes[b].id));
  for (const i of order) {
    const r = routes[i];
    const near = reachable.paths.has(r.id);
    const line = L.polyline(r.points.map(latLng), { ...options, color: near ? RED : BLACK, className: `path ${r.type}${near ? ' reachable' : ''}` }).addTo(layer);
    lines.push({ line, casing: casings[i], type: r.type });
    marker(middle(r.points), `<span>${r.turns}</span>`, 'turns', { title: `${r.turns} turni` }).addTo(layer);
  }

  const popup = { closeButton: false, maxWidth: 290, minWidth: 250 };
  const places = {};
  for (const [id, p] of Object.entries(POINTS)) {
    if (!known.points.has(id)) continue;
    const number = id.startsWith('L') ? `<text x="16" y="${p.type === 'santuario' ? 25 : 21}">${id.slice(1)}</text>` : '';
    const content = popupContent(id, p, reachable);
    const place = !['crocevia', 'riva'].includes(p.type);
    const marks = [
      place && id !== state.group && !(id in state.visited) && 'seen',
      place && state.looted.includes(id) && 'looted',
    ].filter(Boolean);
    const label = [p.name, ...marks.map((key) => MARKS[key].name.toLowerCase())].join(', ');
    const m = marker(p.at, `${content ? '<i class="hit"></i>' : ''}<svg viewBox="0 0 32 32" role="img" aria-label="${label}">${SHAPES[p.type]}${number}</svg>${marks.map((key) => markIcon(key, 'mark')).join('')}`,
      `point ${p.type}${reachable.nodes.has(id) ? ' reachable' : ''}${state.onMove && content && id !== state.group && reachable.nodes.has(id) ? ' target' : ''}`, { zIndexOffset: 100, interactive: !!content, keyboard: !!content }).addTo(layer);
    if (!content) continue;
    places[id] = m.bindPopup(content, popup);
    // Il pop-up non deve finire sotto l'header o la barra.
    m.on('preclick click keypress', () => Object.assign(m.getPopup().options, {
      autoPanPaddingTopLeft: L.point(8, inset.top + 8), autoPanPaddingBottomRight: L.point(8, inset.bottom + 8),
    }));
  }

  const here = POINTS[state.group];
  const pin = marker(here.at, `<div class="pin" role="img" aria-label="Il gruppo è qui: ${here.name}">
    <svg viewBox="0 0 40 48"><path d="M20 47C9 33 3 26 3 18a17 17 0 1134 0c0 8-6 15-17 29z"/><g><circle cx="15" cy="15" r="4"/><circle cx="26" cy="15" r="4"/><path d="M8 27c0-9 14-9 14 0zM21 27c0-4-1-6-2-7 5-3 13 0 13 7z"/></g></svg>
  </div>`, 'group', { zIndexOffset: 1000, interactive: true, keyboard: false }).addTo(layer);
  // Toccare il gruppo equivale a toccare il luogo in cui si trova.
  pin.on('click', () => places[state.group]?.openPopup());
}

// Simboli e linee crescono con lo zoom, entro un minimo e un massimo leggibili.
function resize() {
  const scale = 2 ** map.getZoom();
  const k = Math.min(1.15, Math.max(0.5, scale * 1.1));
  const box = map.getContainer();
  box.style.setProperty('--k', k);
  box.classList.toggle('overview', scale < 0.55); // da lontano niente numeri e nomi: si sovrapporrebbero
  for (const { line, casing, type } of lines) {
    const dashArray = DASH[type]?.map((n) => n * k).join(' ') ?? null;
    casing.setStyle({ weight: 8 * k });
    line.setStyle({ weight: 4 * k, dashArray });
  }
}

function build(container) {
  map = L.map(container, {
    crs: L.CRS.Simple, zoomSnap: 0, zoomDelta: 0.5, wheelPxPerZoomLevel: 120,
    maxZoom: 1.5, attributionControl: false, zoomControl: false, maxBoundsViscosity: 0.8,
  });
  L.imageOverlay('assets/mappa-inchiostro.webp', bounds, { alt: 'Mappa del territorio', className: 'map-image' }).addTo(map);

  for (const r of REGIONS) {
    L.polygon(r.edge.map(latLng), { color: r.color, weight: 1, fillOpacity: r.fill ?? 0.2, interactive: false, className: 'region' }).addTo(map);
    marker(r.label, `<span>${r.name}</span>`, 'region-name').addTo(map);
  }

  layer = L.layerGroup().addTo(map);

  // Il pop-up si chiude toccando altrove: sulla mappa ci pensa Leaflet (non quando si trascina), fuori lo facciamo qui.
  document.addEventListener('click', (e) => {
    if (!container.contains(e.target) || e.target.closest('.map-controls')) map.closePopup();
  }, true);
  const controls = L.control({ position: 'bottomright' });
  controls.onAdd = () => {
    const box = L.DomUtil.create('div', 'map-controls');
    const button = (label, html, onclick) => Object.assign(L.DomUtil.create('button', 'icon-button', box),
      { type: 'button', innerHTML: html, title: label, ariaLabel: label, onclick });
    button('Legenda', INFO_ICON, openLegend);
    button('Reimposta la vista', '⤢', startView);
    L.DomEvent.disableClickPropagation(box);
    return box;
  };
  controls.addTo(map);

  map.on('zoomend', resize);
}

// Adatta i limiti allo schermo: il massimo rimpicciolimento è la mappa intera.
function limits() {
  map.setMinZoom(-5);
  map.setMinZoom(map.getBoundsZoom(bounds, false, L.point(8, inset.top + inset.bottom)));
  map.setMaxBounds(L.latLngBounds(bounds).pad(0.5));
}

export function setSigns(data) {
  signs = data;
  if (map) { draw(); resize(); }
}

let shownFor = null;
// Mostra la mappa. A ogni apertura della sezione la vista riparte centrata sul gruppo.
export function showMap(container, key, space, next) {
  const opening = container.hidden;
  container.hidden = false;
  inset = space;
  if (!map) build(container);
  map.invalidateSize();
  container.style.setProperty('--bottom', `${space.bottom}px`);
  const moved = next.group !== state.group;
  // Si ridisegna solo se qualcosa è cambiato, per non chiudere un pop-up aperto.
  const drawn = JSON.stringify([next.group, next.trail, next.visited, next.looted, !!next.onMove, next.waiting]);
  const changed = drawn !== JSON.stringify([state.group, state.trail, state.visited, state.looted, !!state.onMove, state.waiting]) || !layer.getLayers().length;
  state = next;
  const fresh = shownFor !== key || opening;
  shownFor = key;
  if (fresh) limits();
  if (changed) draw();
  if (fresh) { map.closePopup(); startView(); } else if (moved) centerOnGroup(map.getZoom());
  if (fresh || changed) resize();
}

addEventListener('resize', () => {
  if (map && !map.getContainer().hidden) { map.invalidateSize(); limits(); }
});
