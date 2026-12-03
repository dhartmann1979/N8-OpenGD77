// N8 OpenGD77 CPS – Oberflaeche
const T = window.__TAURI__;
const invoke = (cmd, args) => T.core.invoke(cmd, args);
const dialog = T.dialog;
const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const mhz = (hz) => (hz / 1e6).toFixed(5).replace(/0{1,2}$/, '');
const toHz = (s) => Math.round(parseFloat(String(s).replace(',', '.')) * 1e6);

// Dateipfad anzeigen: bei Platzmangel wird vorne gekuerzt, der Dateiname bleibt sichtbar
function setFile(id, path) {
  const el = $(id);
  el.textContent = '';
  const span = document.createElement('bdi');
  span.textContent = path;
  el.appendChild(span);
  el.title = path;
}
window.n8SetFile = setFile;

const state = { fwFile: null, offFile: null, busy: false, view: null, zone: 0, group: 0, presets: [], bands: [], editing: null,
  sel: new Set(), sort: { key: 'number', dir: 1 }, settings: { locator: '', repeatermap_token: '' } };
const cp = () => state.view.codeplug;

function toast(text, kind = 'ok') {
  const el = $('toast');
  el.textContent = text;
  el.className = `toast ${kind}`;
  clearTimeout(toast.t);
  toast.t = setTimeout(() => el.classList.add('hidden'), kind === 'bad' ? 9000 : 4000);
}

function setBusy(busy) {
  state.busy = busy;
  document.querySelectorAll('button.btn').forEach((b) => { if (busy) b.dataset.wasDisabled = b.disabled; b.disabled = busy || (b.dataset.wasDisabled === 'true'); });
  if (!busy) { $('btn-flash').disabled = !state.fwFile; $('progress').classList.add('hidden'); }
}

async function run(task) {
  if (state.busy) return;
  setBusy(true);
  try { const msg = await task(); if (msg) toast(msg, 'ok'); }
  catch (e) { toast(String(e), 'bad'); }
  finally { setBusy(false); }
}

T.event.listen('progress', ({ payload }) => {
  $('progress').classList.remove('hidden');
  $('progress-fill').style.width = `${Math.round(payload.fraction * 100)}%`;
  $('progress-text').textContent = `${payload.message} · ${Math.round(payload.fraction * 100)} %`;
});

// Tabs
document.querySelectorAll('.tabs button').forEach((b) => b.addEventListener('click', () => {
  document.querySelectorAll('.tabs button').forEach((x) => x.classList.toggle('active', x === b));
  document.querySelectorAll('.tab').forEach((s) => s.classList.toggle('hidden', s.id !== `tab-${b.dataset.tab}`));
  if (b.dataset.tab === 'lists') loadLists();
  if (b.dataset.tab === 'home') renderHomeIds().catch(() => {});
}));

// ------------------------------------------------------------------ Codeplug-Ansicht

function setView(v) {
  state.view = v;
  render();
}

// Aenderungen speichern (kurz verzoegert, damit Tippen nicht jedes Mal schreibt)
let saveTimer = null;
function changed(now = false) {
  clearTimeout(saveTimer);
  const go = async () => {
    try { setView(await invoke('save_codeplug', { codeplug: cp() })); }
    catch (e) { toast(String(e), 'bad'); }
  };
  if (now) return go();
  saveTimer = setTimeout(go, 400);
}

function render() {
  const v = state.view;
  const ff = v.freifunk;
  const chip = $('chip-ff');
  chip.textContent = `Freifunk: ${ff ? 'an' : 'aus'}`;
  chip.className = `chip toggle ${ff ? 'ff-on' : ''}`;
  $('ff-banner').classList.toggle('hidden', !ff);
  if (document.activeElement !== $('cp-call')) $('cp-call').value = cp().callsign;
  if (document.activeElement !== $('cp-id')) $('cp-id').value = cp().dmr_id || '';
  $('cp-stats').innerHTML = `<dt>Kanäle</dt><dd>${cp().channels.length}</dd><dt>Zonen</dt><dd>${cp().zones.length}</dd>
    <dt>Kontakte</dt><dd>${cp().contacts.length}</dd><dt>RX-Gruppen</dt><dd>${cp().rx_groups.length}</dd>
    <dt>Vorlage</dt><dd>${v.has_device_image ? 'vom Gerät' : 'leer (noch nicht gelesen)'}</dd>`;
  renderChannels(); renderZones(); renderContacts(); renderGroups(); renderHome();
}

$('chip-ff').addEventListener('click', () => run(async () => {
  const on = !state.view.freifunk;
  if (on) {
    const ok = await dialog.confirm('Freifunk-Modus einschalten?\n\nGesendet wird dann nur noch auf PMR446 und Freenet mit höchstens 500 mW. Alle anderen Kanäle werden beim Schreiben auf „nur Empfang“ gesetzt, und die N8-Firmware sperrt das Senden außerhalb dieser Kanäle auch im VFO.', { title: 'Freifunk-Modus', kind: 'warning' });
    if (!ok) return;
  }
  setView(await invoke('set_freifunk', { on }));
  return on ? 'Freifunk-Modus an' : 'Freifunk-Modus aus';
}));

$('cp-call').addEventListener('input', (e) => { cp().callsign = e.target.value.toUpperCase().slice(0, 8); changed(); });
$('cp-id').addEventListener('input', (e) => { cp().dmr_id = Math.max(0, Math.min(16777215, parseInt(e.target.value, 10) || 0)); changed(); });

// ------------------------------------------------------------------ Kanaele

function toneText(c) {
  if (c.mode === 'dmr') return `CC${c.color_code} · TS${c.timeslot}`;
  return [c.rx_tone && `RX ${c.rx_tone}`, c.tx_tone && `TX ${c.tx_tone}`].filter(Boolean).join(' · ') || '–';
}

function powerText(p) { return p === 0 ? 'Grundeinst.' : state.view.power_levels[p - 1]; }

function bandGroup(hz) { const b = bandOf(hz); return b ? b.name.split(':')[0].trim() : ''; }

function visibleChannels() {
  const q = $('ch-filter').value.trim().toLowerCase();
  const mode = $('ch-mode-filter').value;
  const band = $('ch-band-filter').value;
  const { key, dir } = state.sort;
  const val = (c) => (key === 'band' ? bandGroup(c.rx_hz) : key === 'name' ? c.name.toLowerCase() : c[key]);
  return cp().channels
    .filter((c) => (!q || c.name.toLowerCase().includes(q) || mhz(c.rx_hz).includes(q) || mhz(c.tx_hz).includes(q))
      && (!mode || c.mode === mode) && (!band || bandGroup(c.rx_hz) === band))
    .sort((a, b) => { const x = val(a), y = val(b); return (x < y ? -1 : x > y ? 1 : a.number - b.number) * dir; });
}

function renderChannels() {
  const rows = visibleChannels();
  const known = new Set(cp().channels.map((c) => c.number));
  state.sel.forEach((n) => { if (!known.has(n)) state.sel.delete(n); });
  // Bandfilter mit den Baendern, die im Codeplug vorkommen
  const bf = $('ch-band-filter'); const cur = bf.value;
  const groups = [...new Set(cp().channels.map((c) => bandGroup(c.rx_hz) || ''))].filter(Boolean).sort();
  bf.innerHTML = '<option value="">Alle Bänder</option>' + groups.map((g) => `<option>${esc(g)}</option>`).join('');
  bf.value = groups.includes(cur) ? cur : '';
  $('ch-table').tBodies[0].innerHTML = rows.map((c) => {
    const notes = state.view.notes[c.number] || [];
    const hint = c.rx_only ? '<span class="tag">nur RX</span>' : '';
    return `<tr data-n="${c.number}" class="${notes.length ? 'warn' : ''} ${state.sel.has(c.number) ? 'picked' : ''}"><td class="sel"><input type="checkbox" data-n="${c.number}" ${state.sel.has(c.number) ? 'checked' : ''}></td><td>${c.number}</td><td>${esc(c.name)}</td>
      <td class="num">${mhz(c.rx_hz)}</td><td class="num">${mhz(c.tx_hz)}</td><td class="dim">${esc(bandOf(c.rx_hz)?.name || '')}</td><td><span class="tag ${c.mode}">${c.mode.toUpperCase()}</span></td>
      <td>${esc(powerText(c.power))}</td><td>${esc(toneText(c))}</td><td>${hint}${notes.map((n) => `<div class="small">${esc(n)}</div>`).join('')}</td></tr>`;
  }).join('');
  document.querySelectorAll('#ch-table th[data-sort]').forEach((th) => {
    th.classList.toggle('asc', th.dataset.sort === state.sort.key && state.sort.dir > 0);
    th.classList.toggle('desc', th.dataset.sort === state.sort.key && state.sort.dir < 0);
  });
  $('ch-all').checked = rows.length > 0 && rows.every((c) => state.sel.has(c.number));
  $('ch-count').textContent = `${rows.length} von ${cp().channels.length} Kanälen · ${1024 - cp().channels.length} frei`;
  $('ch-empty').classList.toggle('hidden', cp().channels.length > 0);
  renderBulk();
}

function renderBulk() {
  const n = state.sel.size;
  $('ch-bulk').classList.toggle('hidden', n === 0);
  $('ch-sel-count').textContent = `${n} ausgewählt`;
  $('bulk-power').innerHTML = '<option value="">Leistung …</option><option value="0">Grundeinstellung</option>'
    + state.view.power_levels.map((p, i) => `<option value="${i + 1}">${p}</option>`).join('');
  $('bulk-cc').innerHTML = '<option value="">Color Code …</option>' + [...Array(16).keys()].map((i) => `<option value="${i}">CC ${i}</option>`).join('');
  $('bulk-zone').innerHTML = '<option value="">In Zone …</option>' + cp().zones.map((z, i) => `<option value="${i}">${esc(z.name)}</option>`).join('')
    + '<option value="new">Neue Zone …</option>';
}

function selected() { return cp().channels.filter((c) => state.sel.has(c.number)); }

$('ch-filter').addEventListener('input', renderChannels);
$('ch-mode-filter').addEventListener('change', renderChannels);
$('ch-band-filter').addEventListener('change', renderChannels);
document.querySelectorAll('#ch-table th[data-sort]').forEach((th) => th.addEventListener('click', () => {
  state.sort = { key: th.dataset.sort, dir: state.sort.key === th.dataset.sort ? -state.sort.dir : 1 };
  renderChannels();
}));
$('ch-all').addEventListener('change', (e) => {
  visibleChannels().forEach((c) => (e.target.checked ? state.sel.add(c.number) : state.sel.delete(c.number)));
  renderChannels();
});
$('bulk-none').addEventListener('click', () => { state.sel.clear(); renderChannels(); });

// Sammelaenderung: gilt fuer alle markierten Kanaele
function bulkSet(id, apply) {
  $(id).addEventListener('change', async (e) => {
    const v = e.target.value; e.target.value = '';
    if (v === '' || !state.sel.size) return;
    await apply(v);
    changed(true);
  });
}
bulkSet('bulk-power', (v) => selected().forEach((c) => { c.power = +v; }));
bulkSet('bulk-mode', (v) => selected().forEach((c) => { c.mode = v; }));
bulkSet('bulk-ts', (v) => selected().forEach((c) => { c.timeslot = +v; }));
bulkSet('bulk-cc', (v) => selected().forEach((c) => { c.color_code = +v; }));
bulkSet('bulk-rxonly', (v) => selected().forEach((c) => { c.rx_only = v === '1'; }));
bulkSet('bulk-zone', async (v) => {
  let z = cp().zones[+v];
  if (v === 'new') {
    if (cp().zones.length >= 68) return toast('Höchstens 68 Zonen', 'bad');
    z = { name: `Zone ${cp().zones.length + 1}`, channels: [] };
    cp().zones.push(z);
  }
  const add = selected().map((c) => c.number).filter((n) => !z.channels.includes(n));
  const room = 80 - z.channels.length;
  z.channels.push(...add.slice(0, room));
  toast(add.length > room ? `Zone „${z.name}“ ist voll (80), ${add.length - room} nicht aufgenommen` : `${Math.min(add.length, room)} Kanäle in „${z.name}“`, add.length > room ? 'bad' : 'ok');
});
$('bulk-dup').addEventListener('click', () => {
  const copies = selected().map((c) => ({ ...c, name: `${c.name.slice(0, 14)} 2` }));
  state.sel.clear();
  addChannels(copies, null);
});
$('bulk-del').addEventListener('click', () => run(async () => {
  const n = state.sel.size;
  if (!await dialog.confirm(`${n} Kanäle löschen? Sie werden auch aus allen Zonen entfernt.`, { title: 'Kanäle löschen', kind: 'warning' })) return;
  cp().channels = cp().channels.filter((c) => !state.sel.has(c.number));
  cp().zones.forEach((z) => { z.channels = z.channels.filter((x) => !state.sel.has(x)); });
  state.sel.clear();
  await changed(true);
  return `${n} Kanäle gelöscht`;
}));
$('bulk-list').addEventListener('click', () => run(async () => {
  const name = ($('ul-name').value || '').trim() || `Auswahl ${new Date().toISOString().slice(0, 10)}`;
  const items = selected().map((c, i) => ({ id: i, list: name, name: c.name, rx_hz: c.rx_hz, tx_hz: c.tx_hz, dmr: c.mode === 'dmr',
    tone: c.tx_tone, rx_only: c.rx_only, note: '' }));
  state.presets = await invoke('save_user_list', { list: name, items });
  return `Eigene Liste „${name}“ mit ${items.length} Einträgen gespeichert`;
}));
$('btn-ch-renumber').addEventListener('click', () => run(async () => {
  if (!await dialog.confirm('Alle Kanäle lückenlos ab 1 nummerieren (Reihenfolge bleibt)? Zonen werden angepasst.', { title: 'Neu nummerieren' })) return;
  const map = new Map();
  cp().channels.sort((a, b) => a.number - b.number).forEach((c, i) => { map.set(c.number, i + 1); c.number = i + 1; });
  cp().zones.forEach((z) => { z.channels = z.channels.map((n) => map.get(n)).filter(Boolean); });
  state.sel.clear();
  await changed(true);
  return 'Kanäle neu nummeriert';
}));

// Austausch: CSV und qdmr
$('ch-exchange').addEventListener('change', (e) => {
  const v = e.target.value; e.target.value = '';
  if (v === 'csv-export') run(async () => {
    await changed(true);
    const f = await dialog.save({ defaultPath: `${cp().callsign || 'kanaele'}.csv`, filters: [{ name: 'CSV', extensions: ['csv'] }] });
    return f ? invoke('export_channels_csv', { file: f }) : null;
  });
  if (v === 'csv-import') run(async () => {
    await changed(true);
    const f = await dialog.open({ filters: [{ name: 'CSV', extensions: ['csv', 'txt'] }] });
    if (!f) return;
    const r = await invoke('read_channels_csv', { file: f });
    addChannels(r.channels.map((c) => { const { number, ...rest } = c; return rest; }), null);
    if (r.notes.length) toast(`${r.channels.length} Kanäle übernommen, ${r.notes.length} Zeilen übersprungen: ${r.notes.slice(0, 3).join('; ')}`, 'bad');
  });
  if (v === 'qdmr') run(async () => {
    await changed(true);
    const f = await dialog.save({ defaultPath: `${cp().callsign || 'codeplug'}-qdmr.yaml`, filters: [{ name: 'qdmr-Codeplug', extensions: ['yaml'] }] });
    return f ? invoke('export_qdmr', { file: f }) : null;
  });
});
let lastPicked = null;
$('ch-table').addEventListener('click', (e) => {
  const tr = e.target.closest('tr[data-n]');
  if (!tr) return;
  const n = +tr.dataset.n;
  if (e.target.matches('input[type=checkbox]') || e.ctrlKey || e.metaKey || e.shiftKey) {
    if (e.shiftKey && lastPicked !== null) {
      // Bereich zwischen letzter und aktueller Auswahl markieren
      const vis = visibleChannels().map((c) => c.number);
      const [a, b] = [vis.indexOf(lastPicked), vis.indexOf(n)].sort((x, y) => x - y);
      vis.slice(a, b + 1).forEach((x) => state.sel.add(x));
    } else if (state.sel.has(n)) state.sel.delete(n); else state.sel.add(n);
    lastPicked = n;
    renderChannels();
    return;
  }
  editChannel(cp().channels.find((c) => c.number === n));
});

function freeChannelNumber() {
  const used = new Set(cp().channels.map((c) => c.number));
  for (let n = 1; n <= 1024; n++) if (!used.has(n)) return n;
  return null;
}

function newChannel(over = {}) {
  return { number: freeChannelNumber(), name: '', rx_hz: 145500000, tx_hz: 145500000, mode: 'fm', power: 0, wide: false, rx_only: false,
    rx_tone: '', tx_tone: '', color_code: 1, timeslot: 1, contact: 0, rx_group: 0, tot: 0, squelch: 0, skip_all: false, skip_zone: false, ...over };
}

// Freifunk-Regeln wie im Kern: fuer die Vorschau im Editor
const FREENET = [149025000, 149037500, 149050000, 149087500, 149100000, 149112500];
// Ueberlappen sich Bereiche (z. B. LPD433 im 70-cm-Band), gewinnt ein Sendeband vor einem reinen Empfangsband,
// danach der schmalste Bereich
function bandOf(hz) {
  const hits = state.bands.filter((b) => hz >= b.from_hz && hz <= b.to_hz);
  hits.sort((x, y) => (x.tx === 'nein') - (y.tx === 'nein') || (x.to_hz - x.from_hz) - (y.to_hz - y.from_hz));
  return hits[0] || null;
}
async function loadBands() { if (!state.bands.length) state.bands = await invoke('bands'); return state.bands; }
const BAND_TX = { afu: 'mit Amateurfunk-Zulassung', pmr446: 'lizenzfrei (Freifunk)', freenet: 'lizenzfrei (Freifunk)', nein: 'nur Empfang' };
function ffBand(hz) { return hz >= 446000000 && hz <= 446200000 ? 'PMR446' : hz >= 149018750 && hz <= 149118750 ? 'Freenet' : null; }
function ffChannel(hz) {
  const b = ffBand(hz);
  if (b === 'PMR446') { const off = hz - 446006250; return off >= 0 && off % 12500 === 0 && off / 12500 < 16 ? `PMR446 Kanal ${off / 12500 + 1}` : null; }
  if (b === 'Freenet') { const i = FREENET.indexOf(hz); return i >= 0 ? `Freenet Kanal ${i + 1}` : null; }
  return null;
}
function ffNotes(c) {
  const out = [];
  const b = ffBand(c.tx_hz);
  let reason = null;
  if (!b && state.view.freifunk) reason = 'Freifunk-Modus: hier ist nur Empfang erlaubt';
  else if (b && !ffChannel(c.tx_hz)) reason = `${b}: keine zugelassene Kanalfrequenz`;
  else if (b && c.wide) reason = `${b}: nur 12,5 kHz erlaubt`;
  else if (b === 'Freenet' && c.mode === 'dmr') reason = 'Freenet: nur analoges FM erlaubt';
  if (reason && !c.rx_only) out.push(`${reason} – Kanal wird auf „nur Empfang“ gesetzt`);
  if (b && (c.power === 0 || c.power > 3)) out.push('Leistung wird auf 500 mW begrenzt');
  return out;
}

const form = $('ch-form');
function fillSelects() {
  form.band.innerHTML = '<option value="">– frei –</option>' + state.bands.map((b, i) => `<option value="${i}">${esc(b.name)} · ${mhz(b.from_hz)}–${mhz(b.to_hz)}</option>`).join('');
  form.power.innerHTML = '<option value="0">Grundeinstellung</option>' + state.view.power_levels.map((p, i) => `<option value="${i + 1}">${p}</option>`).join('');
  form.contact.innerHTML = '<option value="0">–</option>' + cp().contacts.map((c) => `<option value="${c.number}">${esc(c.name)} (${c.id})</option>`).join('');
  form.rx_group.innerHTML = '<option value="0">–</option>' + cp().rx_groups.map((g) => `<option value="${g.number}">${esc(g.name)}</option>`).join('');
}

function readForm() {
  const f = form;
  return { ...state.editing, number: +f.number.value, name: f.name.value.trim(), rx_hz: toHz(f.rx.value), tx_hz: toHz(f.tx.value),
    mode: f.mode.value, power: +f.power.value, wide: f.wide.value === '1', rx_tone: f.rx_tone.value.trim().toUpperCase(),
    tx_tone: f.tx_tone.value.trim().toUpperCase(), color_code: Math.min(15, Math.max(0, +f.color_code.value || 0)),
    timeslot: +f.timeslot.value, contact: +f.contact.value, rx_group: +f.rx_group.value, tot: Math.min(495, +f.tot.value || 0),
    squelch: Math.min(21, +f.squelch.value || 0), rx_only: f.rx_only.checked, skip_all: f.skip_all.checked, skip_zone: f.skip_zone.checked };
}

function updateFormHints() {
  const c = readForm();
  form.classList.toggle('is-dmr', c.mode === 'dmr');
  const ch = ffChannel(c.tx_hz);
  const band = $('ch-band');
  band.textContent = ch || ffBand(c.tx_hz) || '';
  band.className = `chip ${ch ? 'ff-on' : ''}`;
  band.classList.toggle('hidden', !band.textContent);
  const rb = bandOf(c.rx_hz);
  if (document.activeElement !== form.band) form.band.value = rb ? String(state.bands.indexOf(rb)) : '';
  const tb = bandOf(c.tx_hz);
  const extra = [];
  if (!isNaN(c.tx_hz) && !c.rx_only && (!tb || tb.tx === 'nein')) extra.push(`TX ${mhz(c.tx_hz)} MHz liegt ${tb ? `in „${tb.name}“ (nur Empfang)` : 'in keinem Sendeband'} – bitte „nur Empfang“ setzen`);
  if (tb && tb.tx === 'afu' && !c.rx_only) extra.push(`${tb.name}: Senden nur mit Amateurfunk-Zulassung`);
  $('ch-notes').innerHTML = (isNaN(c.rx_hz) || isNaN(c.tx_hz) ? ['Frequenz bitte in MHz angeben, z. B. 145.500'] : [...ffNotes(c), ...extra]).map((n) => `<li>${esc(n)}</li>`).join('');
}
form.addEventListener('input', updateFormHints);
form.band.addEventListener('change', () => {
  const b = state.bands[+form.band.value];
  if (!b || form.band.value === '') return;
  const rx = toHz(form.rx.value);
  if (!(rx >= b.from_hz && rx <= b.to_hz)) { form.rx.value = mhz(b.from_hz); form.tx.value = mhz(b.from_hz); }
  if (b.tx === 'nein') form.rx_only.checked = true;
  updateFormHints();
});

function editChannel(c, isNew = false) {
  if (!c) return;
  state.editing = { ...c, isNew };
  fillSelects();
  const f = form;
  f.number.value = c.number; f.name.value = c.name; f.rx.value = mhz(c.rx_hz); f.tx.value = mhz(c.tx_hz);
  f.mode.value = c.mode; f.power.value = c.power; f.wide.value = c.wide ? '1' : '0'; f.rx_tone.value = c.rx_tone; f.tx_tone.value = c.tx_tone;
  f.color_code.value = c.color_code; f.timeslot.value = c.timeslot; f.contact.value = c.contact; f.rx_group.value = c.rx_group;
  f.tot.value = c.tot; f.squelch.value = c.squelch; f.rx_only.checked = c.rx_only; f.skip_all.checked = c.skip_all; f.skip_zone.checked = c.skip_zone;
  $('ch-title').textContent = isNew ? 'Neuer Kanal' : `Kanal ${c.number}`;
  $('ch-delete').classList.toggle('hidden', isNew);
  updateFormHints();
  $('ch-dialog').showModal();
}

$('ch-dialog').addEventListener('close', () => {
  const action = $('ch-dialog').returnValue;
  const old = state.editing;
  if (!old) return;
  state.editing = null;
  const list = cp().channels;
  if (action === 'delete') {
    cp().channels = list.filter((c) => c.number !== old.number);
    cp().zones.forEach((z) => { z.channels = z.channels.filter((n) => n !== old.number); });
    changed(true);
    return;
  }
  if (action !== 'save') return;
  const c = readForm();
  delete c.isNew;
  if (!c.name || isNaN(c.rx_hz) || isNaN(c.tx_hz)) { toast('Name und Frequenzen fehlen', 'bad'); return; }
  if (c.number !== old.number && list.some((x) => x.number === c.number)) { toast(`Kanal ${c.number} gibt es schon`, 'bad'); return; }
  cp().channels = list.filter((x) => x.number !== old.number).concat(c).sort((a, b) => a.number - b.number);
  if (!old.isNew && c.number !== old.number) cp().zones.forEach((z) => { z.channels = z.channels.map((n) => (n === old.number ? c.number : n)); });
  changed(true);
});

$('btn-ch-new').addEventListener('click', () => {
  const n = freeChannelNumber();
  if (!n) return toast('Alle 1024 Kanäle sind belegt', 'bad');
  editChannel(newChannel({ number: n }), true);
});

// ------------------------------------------------------------------ Auswahl aus Listen

let pick = null;
function openPick(cfg) {
  pick = cfg;
  $('pick-title').textContent = cfg.title;
  $('pick-list').innerHTML = cfg.lists ? cfg.lists.map((l) => `<option>${esc(l)}</option>`).join('') : '';
  $('pick-list').classList.toggle('hidden', !cfg.lists);
  $('pick-filter').value = '';
  $('pick-zone').checked = false;
  $('pick-mode').classList.toggle('hidden', !cfg.mode);
  if (!cfg.mode) $('pick-radius').classList.add('hidden');
  $('pick-table').tHead.innerHTML = `<tr><th><input type="checkbox" id="pick-all"></th>${cfg.head.map((h) => `<th>${h}</th>`).join('')}</tr>`;
  $('pick-all').addEventListener('change', (e) => $('pick-table').querySelectorAll('tbody input').forEach((i) => { i.checked = e.target.checked; }));
  refreshPick();
  $('pick-dialog').showModal();
}
async function refreshPick() {
  const items = await pick.items($('pick-list').value, $('pick-filter').value.trim());
  pick.current = items;
  $('pick-table').tBodies[0].innerHTML = items.map((it, i) => `<tr><td><input type="checkbox" data-i="${i}"></td>${pick.row(it).map((c) => `<td>${esc(c)}</td>`).join('')}</tr>`).join('');
  $('pick-count').textContent = `${items.length} Einträge`;
}
let pickTimer = null;
$('pick-filter').addEventListener('input', () => { clearTimeout(pickTimer); pickTimer = setTimeout(refreshPick, 200); });
$('pick-list').addEventListener('change', refreshPick);
$('pick-mode').addEventListener('change', refreshPick);
$('pick-radius').addEventListener('change', refreshPick);
$('pick-table').addEventListener('click', (e) => {
  const tr = e.target.closest('tbody tr');
  if (tr && e.target.tagName !== 'INPUT') { const cb = tr.querySelector('input'); cb.checked = !cb.checked; }
});
$('pick-cancel').addEventListener('click', () => $('pick-dialog').close());
$('pick-ok').addEventListener('click', () => {
  const chosen = [...$('pick-table').querySelectorAll('tbody input:checked')].map((i) => pick.current[+i.dataset.i]);
  $('pick-dialog').close();
  if (chosen.length) pick.add(chosen, $('pick-zone').checked ? (pick.zoneName ? pick.zoneName() : pick.title).trim() : null);
});

function addChannels(list, zoneName) {
  const numbers = [];
  for (const c of list) {
    const n = freeChannelNumber();
    if (!n) { toast('Alle 1024 Kanäle sind belegt', 'bad'); break; }
    cp().channels.push(newChannel({ ...c, number: n }));
    numbers.push(n);
  }
  cp().channels.sort((a, b) => a.number - b.number);
  let zoneText = '';
  if (zoneName && numbers.length) {
    // Eine Zone fasst hoechstens 80 Kanaele, bei mehr entstehen Folgezonen
    for (let i = 0, part = 1; i < numbers.length; i += 80, part++) {
      if (cp().zones.length >= 68) { toast('Höchstens 68 Zonen', 'bad'); break; }
      const name = numbers.length > 80 ? `${zoneName.slice(0, 13)} ${part}` : zoneName.slice(0, 16);
      cp().zones.push({ name, channels: numbers.slice(i, i + 80) });
      zoneText = ` und Zone „${name}“ angelegt`;
    }
  }
  changed(true);
  toast(`${numbers.length} Kanäle hinzugefügt${zoneText}`);
}

$('btn-ch-preset').addEventListener('click', async () => {
  state.presets = await invoke('presets');
  const lists = [...new Set(state.presets.map((p) => p.list))];
  openPick({
    title: 'Aus Frequenzliste', lists, head: ['Name', 'RX MHz', 'TX MHz', 'Art', 'Hinweis'],
    zoneName: () => $('pick-list').value,
    items: async (list, q) => state.presets.filter((p) => p.list === list && (!q || p.name.toLowerCase().includes(q.toLowerCase()))),
    row: (p) => [p.name, mhz(p.rx_hz), mhz(p.tx_hz), p.dmr ? 'DMR' : 'FM', p.note],
    add: (items, zone) => addChannels(items.map((p) => ({ name: p.name.slice(0, 16), rx_hz: p.rx_hz, tx_hz: p.tx_hz, mode: p.dmr ? 'dmr' : 'fm',
      tx_tone: p.tone, rx_only: p.rx_only, power: ffBand(p.tx_hz) ? 3 : 0, color_code: 1, timeslot: 1 })), zone),
  });
});

$('btn-ch-rptr').addEventListener('click', async () => {
  // Teilbereiche ("2 m: SSB", "2 m: FM-Simplex" …) zu ganzen Baendern zusammenfassen
  const bands = [];
  for (const x of (await loadBands()).filter((y) => y.tx === 'afu')) {
    const name = x.name.split(':')[0].trim();
    const g = bands.find((y) => y.name === name);
    if (g) { g.from_hz = Math.min(g.from_hz, x.from_hz); g.to_hz = Math.max(g.to_hz, x.to_hz); } else bands.push({ name, from_hz: x.from_hz, to_hz: x.to_hz });
  }
  const ALL = 'Alle Bänder';
  const loc = state.settings.locator;
  $('pick-radius').classList.toggle('hidden', !loc);
  openPick({
    title: loc ? `Aus Relaisliste (Umkreis um ${loc})` : 'Aus Relaisliste (Rufzeichen, Ort, Land oder Netz suchen)',
    head: ['Rufzeichen', 'Ort', 'Art', 'RX MHz', 'TX MHz', 'Ton / CC', 'Band', ...(loc ? ['km'] : []), 'Quelle'],
    lists: [ALL, ...bands.map((b) => b.name)], mode: true,
    zoneName: () => $('pick-filter').value.trim() || ($('pick-list').value === ALL ? 'Relais' : `Relais ${$('pick-list').value}`),
    items: async (list, q) => {
      const b = bands.find((x) => x.name === list);
      const query = { text: q, mode: $('pick-mode').value, near: null, radius_km: loc ? +$('pick-radius').value : 0 };
      const all = await invoke('find_repeaters', { query, locator: loc || '' });
      return b ? all.filter((r) => r.rx_hz >= b.from_hz && r.rx_hz <= b.to_hz) : all;
    },
    row: (r) => [r.callsign, r.city || r.country, r.mode.toUpperCase(), mhz(r.rx_hz), mhz(r.tx_hz), r.mode === 'dmr' ? `CC${r.color_code}` : (r.tone || '–'),
      bandOf(r.rx_hz)?.name.split(':')[0] || '', ...(loc ? [r.distance_km == null ? '?' : Math.round(r.distance_km)] : []), r.network ? `${r.network} (${r.source})` : r.source],
    add: (items, zone) => addChannels(items.map((r) => ({ name: `${r.callsign} ${r.city}`.slice(0, 16).trim(), rx_hz: r.rx_hz, tx_hz: r.tx_hz,
      mode: r.mode === 'fm' ? 'fm' : 'dmr', tx_tone: r.mode === 'fm' ? r.tone : '', color_code: r.color_code, timeslot: 1,
      power: ffBand(r.tx_hz) ? 3 : 0 })), zone),
  });
});

// Kanaele aus dem Bandplan: je Band ein Kanal am Bandanfang, Frequenz danach im Editor anpassen
$('btn-ch-band').addEventListener('click', async () => {
  const bands = await loadBands();
  openPick({
    title: 'Aus Bandplan (je Band ein Kanal am Bandanfang)', head: ['Band', 'von MHz', 'bis MHz', 'Senden', 'Hinweis'],
    zoneName: () => 'Bänder',
    items: async (_l, q) => bands.filter((b) => !q || b.name.toLowerCase().includes(q.toLowerCase())),
    row: (b) => [b.name, mhz(b.from_hz), mhz(b.to_hz), BAND_TX[b.tx] || b.tx, b.note],
    add: (items, zone) => addChannels(items.map((b) => ({ name: b.name.slice(0, 16), rx_hz: b.from_hz, tx_hz: b.from_hz, mode: 'fm',
      rx_only: b.tx === 'nein' || (state.view.freifunk && !ffChannel(b.from_hz)), power: ffBand(b.from_hz) ? 3 : 0, color_code: 1, timeslot: 1 })), zone),
  });
});

// ------------------------------------------------------------------ Zonen

function chName(n) { const c = cp().channels.find((x) => x.number === n); return c ? `${n} · ${c.name}` : `${n} · (fehlt)`; }

function renderZones() {
  const zones = cp().zones;
  state.zone = Math.min(state.zone, Math.max(0, zones.length - 1));
  $('zone-list').innerHTML = zones.map((z, i) => `<li data-i="${i}" class="${i === state.zone ? 'sel' : ''}">${esc(z.name)}<span class="dim small">${z.channels.length}</span></li>`).join('')
    || '<li class="dim">Noch keine Zonen</li>';
  const z = zones[state.zone];
  $('zone-detail').classList.toggle('hidden', !z);
  if (!z) return;
  if (document.activeElement !== $('zone-name')) $('zone-name').value = z.name;
  $('zone-members').innerHTML = z.channels.map((n, i) => `<li data-i="${i}">${esc(chName(n))}<span class="acts"><button data-a="up">▲</button><button data-a="down">▼</button><button data-a="rm">✕</button></span></li>`).join('')
    || '<li class="dim">Kanäle rechts anklicken</li>';
  const q = $('zone-filter').value.trim().toLowerCase();
  $('zone-avail').innerHTML = cp().channels.filter((c) => !z.channels.includes(c.number) && (!q || c.name.toLowerCase().includes(q)))
    .map((c) => `<li data-n="${c.number}">${esc(`${c.number} · ${c.name}`)}<span class="dim small">${mhz(c.rx_hz)}</span></li>`).join('');
}
$('zone-list').addEventListener('click', (e) => { const li = e.target.closest('li[data-i]'); if (li) { state.zone = +li.dataset.i; renderZones(); } });
$('btn-zone-new').addEventListener('click', () => {
  if (cp().zones.length >= 68) return toast('Höchstens 68 Zonen', 'bad');
  cp().zones.push({ name: `Zone ${cp().zones.length + 1}`, channels: [] });
  state.zone = cp().zones.length - 1; changed(true);
});
$('btn-zone-del').addEventListener('click', () => { cp().zones.splice(state.zone, 1); changed(true); });
$('zone-name').addEventListener('input', (e) => { cp().zones[state.zone].name = e.target.value.slice(0, 16); renderZonesListOnly(); changed(); });
function renderZonesListOnly() { const li = $('zone-list').querySelector('li.sel'); if (li) li.firstChild.textContent = cp().zones[state.zone].name; }
$('zone-filter').addEventListener('input', renderZones);
$('zone-avail').addEventListener('click', (e) => {
  const li = e.target.closest('li[data-n]'); if (!li) return;
  const z = cp().zones[state.zone];
  if (z.channels.length >= 80) return toast('Höchstens 80 Kanäle je Zone', 'bad');
  z.channels.push(+li.dataset.n); changed(true);
});
$('zone-members').addEventListener('click', (e) => listAction(e, cp().zones[state.zone].channels));

function listAction(e, arr) {
  const b = e.target.closest('button[data-a]'); if (!b) return;
  const i = +b.closest('li').dataset.i;
  if (b.dataset.a === 'rm') arr.splice(i, 1);
  if (b.dataset.a === 'up' && i > 0) [arr[i - 1], arr[i]] = [arr[i], arr[i - 1]];
  if (b.dataset.a === 'down' && i < arr.length - 1) [arr[i + 1], arr[i]] = [arr[i], arr[i + 1]];
  changed(true);
}

// ------------------------------------------------------------------ Kontakte

const CALL = { group: 'Gruppe', private: 'Privat', all: 'Alle' };
function renderContacts() {
  $('ct-table').tBodies[0].innerHTML = cp().contacts.map((c) => `<tr data-n="${c.number}">
    <td>${c.number}</td><td><input value="${esc(c.name)}" maxlength="16" data-f="name"></td>
    <td><input type="number" value="${c.id}" min="1" max="16777215" data-f="id" class="num"></td>
    <td><select data-f="call_type">${Object.entries(CALL).map(([k, v]) => `<option value="${k}" ${k === c.call_type ? 'selected' : ''}>${v}</option>`).join('')}</select></td>
    <td><select data-f="timeslot">${[0, 1, 2].map((t) => `<option value="${t}" ${t === c.timeslot ? 'selected' : ''}>${t || '–'}</option>`).join('')}</select></td>
    <td><button class="icon" data-a="rm" title="Löschen">✕</button></td></tr>`).join('');
}
$('ct-table').addEventListener('input', (e) => {
  const tr = e.target.closest('tr[data-n]'); const f = e.target.dataset.f; if (!tr || !f) return;
  const c = cp().contacts.find((x) => x.number === +tr.dataset.n);
  c[f] = f === 'id' || f === 'timeslot' ? +e.target.value || 0 : e.target.value;
  changed();
});
$('ct-table').addEventListener('click', (e) => {
  if (!e.target.closest('button[data-a=rm]')) return;
  const n = +e.target.closest('tr').dataset.n;
  cp().contacts = cp().contacts.filter((c) => c.number !== n);
  cp().rx_groups.forEach((g) => { g.contacts = g.contacts.filter((x) => x !== n); });
  cp().channels.forEach((c) => { if (c.contact === n) c.contact = 0; });
  changed(true);
});
function freeContactNumber() {
  const used = new Set(cp().contacts.map((c) => c.number));
  for (let n = 1; n <= 1024; n++) if (!used.has(n)) return n;
  return null;
}
function addContact(name, id, callType = 'group') {
  if (cp().contacts.some((c) => c.id === id && c.call_type === callType)) return toast(`${name} ist schon da`);
  const n = freeContactNumber(); if (!n) return toast('Alle 1024 Kontakte sind belegt', 'bad');
  cp().contacts.push({ number: n, name: name.slice(0, 16), id, call_type: callType, timeslot: 0 });
  cp().contacts.sort((a, b) => a.number - b.number);
  changed(true); toast(`${name} hinzugefügt`);
}
$('btn-ct-new').addEventListener('click', () => addContact('Neu', 9));

async function searchTg() {
  const list = await invoke('talkgroups', { query: $('tg-filter').value });
  $('tg-list').innerHTML = list.map((t) => `<li data-id="${t.id}" data-name="${esc(t.name)}">${t.id} · ${esc(t.name)}<span class="dim small">${esc(t.network)}</span></li>`).join('');
}
async function searchIds() {
  const q = $('id-filter').value.trim();
  if (q.length < 2) { $('id-list').innerHTML = ''; return; }
  const list = await invoke('find_ids', { query: q });
  $('id-list').innerHTML = list.map((t) => `<li data-id="${t.id}" data-name="${esc(t.callsign)}">${t.id} · ${esc(t.callsign)} ${esc(t.name)}</li>`).join('')
    || '<li class="dim">Nichts gefunden – Listen schon aktualisiert?</li>';
}
let tgTimer = null;
$('tg-filter').addEventListener('input', () => { clearTimeout(tgTimer); tgTimer = setTimeout(searchTg, 200); });
$('id-filter').addEventListener('input', () => { clearTimeout(tgTimer); tgTimer = setTimeout(searchIds, 250); });
$('tg-list').addEventListener('click', (e) => { const li = e.target.closest('li[data-id]'); if (li) addContact(li.dataset.name, +li.dataset.id, 'group'); });
$('id-list').addEventListener('click', (e) => { const li = e.target.closest('li[data-id]'); if (li) addContact(li.dataset.name, +li.dataset.id, 'private'); });

// ------------------------------------------------------------------ RX-Gruppen

function ctName(n) { const c = cp().contacts.find((x) => x.number === n); return c ? `${c.name} (${c.id})` : `${n} (fehlt)`; }
function renderGroups() {
  const gs = cp().rx_groups;
  state.group = Math.min(state.group, Math.max(0, gs.length - 1));
  $('grp-list').innerHTML = gs.map((g, i) => `<li data-i="${i}" class="${i === state.group ? 'sel' : ''}">${esc(g.name)}<span class="dim small">${g.contacts.length}</span></li>`).join('')
    || '<li class="dim">Noch keine RX-Gruppen</li>';
  const g = gs[state.group];
  $('grp-detail').classList.toggle('hidden', !g);
  if (!g) return;
  if (document.activeElement !== $('grp-name')) $('grp-name').value = g.name;
  $('grp-members').innerHTML = g.contacts.map((n, i) => `<li data-i="${i}">${esc(ctName(n))}<span class="acts"><button data-a="up">▲</button><button data-a="down">▼</button><button data-a="rm">✕</button></span></li>`).join('')
    || '<li class="dim">Kontakte rechts anklicken</li>';
  $('grp-avail').innerHTML = cp().contacts.filter((c) => c.call_type !== 'private' && !g.contacts.includes(c.number))
    .map((c) => `<li data-n="${c.number}">${esc(c.name)}<span class="dim small">${c.id}</span></li>`).join('');
}
$('grp-list').addEventListener('click', (e) => { const li = e.target.closest('li[data-i]'); if (li) { state.group = +li.dataset.i; renderGroups(); } });
$('btn-grp-new').addEventListener('click', () => {
  const used = new Set(cp().rx_groups.map((g) => g.number));
  let n = 1; while (used.has(n)) n++;
  if (n > 76) return toast('Höchstens 76 RX-Gruppen', 'bad');
  cp().rx_groups.push({ number: n, name: `Gruppe ${n}`, contacts: [] });
  cp().rx_groups.sort((a, b) => a.number - b.number);
  state.group = cp().rx_groups.findIndex((g) => g.number === n); changed(true);
});
$('btn-grp-del').addEventListener('click', () => {
  const g = cp().rx_groups.splice(state.group, 1)[0];
  cp().channels.forEach((c) => { if (c.rx_group === g.number) c.rx_group = 0; });
  changed(true);
});
$('grp-name').addEventListener('input', (e) => { cp().rx_groups[state.group].name = e.target.value.slice(0, 16); changed(); });
$('grp-avail').addEventListener('click', (e) => {
  const li = e.target.closest('li[data-n]'); if (!li) return;
  const g = cp().rx_groups[state.group];
  if (g.contacts.length >= 32) return toast('Höchstens 32 Kontakte je Gruppe', 'bad');
  g.contacts.push(+li.dataset.n); changed(true);
});
$('grp-members').addEventListener('click', (e) => listAction(e, cp().rx_groups[state.group].contacts));

// ------------------------------------------------------------------ Listen und IDs

async function loadSettings() { state.settings = await invoke('get_settings'); $('set-locator').value = state.settings.locator || ''; $('set-rmtoken').value = state.settings.repeatermap_token || ''; }
function bindSetting(id, key, transform = (v) => v) {
  $(id).addEventListener('change', () => run(async () => {
    const v = transform($(id).value.trim());
    await invoke('set_setting', { key, value: v });
    state.settings[key] = v; $(id).value = v;
    return 'Gespeichert';
  }));
}
bindSetting('set-locator', 'locator', (v) => v.toUpperCase());
bindSetting('set-rmtoken', 'repeatermap_token');

async function loadSources() {
  const src = await invoke('repeater_sources');
  $('src-table').tBodies[0].innerHTML = src.map(([n, c]) => `<tr><td>${esc(n)}</td><td class="num">${c.toLocaleString('de-DE')}</td>
    <td><button class="icon" data-src="${esc(n)}" title="Liste entfernen">✕</button></td></tr>`).join('') || '<tr><td colspan="3" class="dim">Noch keine Relais – „Jetzt aktualisieren“ oder CSV einlesen</td></tr>';
  state.presets = await invoke('presets');
  const lists = {};
  state.presets.filter((p) => p.list.startsWith('Eigene: ')).forEach((p) => { lists[p.list] = (lists[p.list] || 0) + 1; });
  $('ul-table').tBodies[0].innerHTML = Object.entries(lists).map(([n, c]) => `<tr><td>${esc(n.slice(8))}</td><td class="num">${c}</td>
    <td><button class="icon" data-ul="${esc(n)}" title="Liste löschen">✕</button></td></tr>`).join('') || '<tr><td colspan="3" class="dim">Noch keine eigenen Listen</td></tr>';
}
$('src-table').addEventListener('click', (e) => { const b = e.target.closest('button[data-src]'); if (b) run(async () => {
  if (!await dialog.confirm(`Relaisliste „${b.dataset.src}“ entfernen?`, { title: 'Relaisliste' })) return;
  const msg = await invoke('delete_repeater_source', { source: b.dataset.src }); await loadSources(); return msg; }); });
$('ul-table').addEventListener('click', (e) => { const b = e.target.closest('button[data-ul]'); if (b) run(async () => {
  if (!await dialog.confirm(`Eigene Liste „${b.dataset.ul.slice(8)}“ löschen?`, { title: 'Eigene Liste' })) return;
  state.presets = await invoke('delete_user_list', { list: b.dataset.ul }); await loadSources(); return 'Liste gelöscht'; }); });
$('btn-src-import').addEventListener('click', () => run(async () => {
  const f = await dialog.open({ filters: [{ name: 'CSV', extensions: ['csv', 'txt'] }] });
  if (!f) return;
  const msg = await invoke('import_repeaters_csv', { file: f, source: $('src-name').value });
  await loadSources(); return msg;
}));
$('btn-ul-import').addEventListener('click', () => run(async () => {
  const name = $('ul-name').value.trim();
  if (!name) { $('ul-name').focus(); return 'Bitte zuerst einen Namen für die Liste eingeben'; }
  const f = await dialog.open({ filters: [{ name: 'CSV', extensions: ['csv', 'txt'] }] });
  if (!f) return;
  const r = await invoke('read_channels_csv', { file: f });
  const items = r.channels.map((c, i) => ({ id: i, list: name, name: c.name, rx_hz: c.rx_hz, tx_hz: c.tx_hz, dmr: c.mode === 'dmr', tone: c.tx_tone, rx_only: c.rx_only, note: '' }));
  state.presets = await invoke('save_user_list', { list: name, items });
  await loadSources();
  return `Eigene Liste „${name}“ mit ${items.length} Einträgen angelegt`;
}));

async function loadLists() {
  await Promise.all([loadSettings(), loadSources()]);
  const s = await invoke('id_stats');
  $('id-stats').innerHTML = `<dt>DMR-IDs gesamt</dt><dd>${s.total.toLocaleString('de-DE')}</dd>
    <dt>davon FreeRadioID</dt><dd>${s.freeradioid.toLocaleString('de-DE')}</dd><dt>davon RadioID</dt><dd>${s.radioid.toLocaleString('de-DE')}</dd><dt>davon N8schicht</dt><dd>${(s.n8schicht || 0).toLocaleString('de-DE')}</dd>`;
  if (!$('band-table').tBodies[0].rows.length) {
    const bands = await loadBands();
    const TX = BAND_TX;
    $('band-table').tBodies[0].innerHTML = bands.map((b) => `<tr class="${b.tx === 'pmr446' || b.tx === 'freenet' ? 'ff' : ''}"><td>${esc(b.name)}</td>
      <td class="num">${mhz(b.from_hz)}</td><td class="num">${mhz(b.to_hz)}</td><td>${TX[b.tx] || b.tx}</td><td class="dim">${esc(b.note)}</td></tr>`).join('');
  }
}

$('btn-update').addEventListener('click', () => run(async () => {
  const report = await invoke('update_lists');
  $('update-report').innerHTML = report.map(([n, r]) => `<li class="${r.startsWith('Fehler') ? 'bad' : ''}"><b>${esc(n)}:</b> ${esc(r)}</li>`).join('');
  await loadLists();
  await renderHomeIds();
  $('home-updated').textContent = `Zuletzt geholt: ${new Date().toLocaleString('de-DE')}`;
  return 'Listen aktualisiert';
}));

$('btn-write-ids').addEventListener('click', () => run(async () => {
  const ok = await dialog.confirm('DMR-IDs aufs Gerät schreiben? Das Gerät startet danach neu.', { title: 'DMR-IDs schreiben', kind: 'warning' });
  if (!ok) return;
  return invoke('write_dmr_ids', { port: $('port').value || null, textLen: +$('id-len').value, prefer: $('id-prefer').value.split(/[ ,;]+/), sources: idSources() });
}));

// ------------------------------------------------------------------ Geraet und Datei

async function scan() {
  const d = await invoke('scan_devices');
  const cps = $('chip-cps');
  cps.textContent = d.cps_ports.length ? `CPS: ${d.cps_ports.join(', ')}` : 'CPS: kein Gerät';
  cps.className = `chip ${d.cps_ports.length ? 'ok' : ''}`;
  const boot = $('chip-boot');
  boot.textContent = `Bootloader: ${d.bootloader ?? '–'}`;
  boot.className = `chip ${d.bootloader ? 'warn' : ''}`;
  if (d.dfu) { boot.textContent = `Bootloader: ${d.bootloader ? d.bootloader + ' · ' : ''}STM32 ${d.dfu}`; boot.className = 'chip warn'; }
  const sel = $('port');
  const cur = sel.value;
  sel.innerHTML = '<option value="">automatisch</option>' + d.cps_ports.map((p) => `<option>${esc(p)}</option>`).join('');
  sel.value = d.cps_ports.includes(cur) ? cur : '';
  $('home-dev').textContent = d.cps_ports.length ? `Verbunden: ${d.cps_ports[0]}` : d.bootloader || d.dfu ? 'Gerät steht im Bootloader. Für den Codeplug normal einschalten.' : 'Einschalten und per USB anstecken.';
  $('home-dev').classList.toggle('ok', !!d.cps_ports.length);
}
$('btn-scan').addEventListener('click', () => run(scan));

$('btn-read').addEventListener('click', () => run(async () => {
  if (cp().channels.length) {
    const ok = await dialog.confirm('Der Codeplug im CPS wird durch den Inhalt des Geräts ersetzt. Weiter?', { title: 'Vom Gerät lesen', kind: 'warning' });
    if (!ok) return;
  }
  const msg = await invoke('read_device', { port: $('port').value || null });
  setView(await invoke('get_codeplug'));
  return msg;
}));

$('btn-write').addEventListener('click', () => run(async () => {
  await changed(true);
  const notes = Object.values(state.view.notes).flat().length;
  const ok = await dialog.confirm(`Codeplug aufs Gerät schreiben?${notes ? `\n\n${notes} Hinweise der Freifunk-Regeln werden dabei angewendet.` : ''}\nDas Gerät startet danach neu.`, { title: 'Codeplug schreiben', kind: 'warning' });
  if (!ok) return;
  return invoke('write_device', { port: $('port').value || null });
}));

$('btn-import').addEventListener('click', () => run(async () => {
  const f = await dialog.open({ filters: [{ name: 'Codeplug', extensions: ['g77', 'bin'] }] });
  if (!f) return;
  setView(await invoke('import_file', { file: f }));
  return 'Codeplug geöffnet';
}));

$('btn-export').addEventListener('click', () => run(async () => {
  await changed(true);
  const f = await dialog.save({ defaultPath: `${cp().callsign || 'codeplug'}.g77`, filters: [{ name: 'Codeplug', extensions: ['g77'] }] });
  if (!f) return;
  return invoke('export_file', { file: f });
}));

// ------------------------------------------------------------------ Firmware

$('btn-pick-fw').addEventListener('click', () => run(async () => {
  const f = await dialog.open({ filters: [{ name: 'Firmware', extensions: ['bin'] }] });
  if (!f) return;
  state.fwFile = f; setFile('fw-file', f);
  const n = f.split(/[\\/]/).pop();
  const r = /GD77s/i.test(n) ? 'GD77S' : /GD77/i.test(n) ? 'GD77' : /DM1801/i.test(n) ? 'DM1801' : /RD5R/i.test(n) ? 'RD5R'
    : /DM-?1701/i.test(n) ? 'stm:DM1701' : /RT-?3S|MD-?UV3[89]0/i.test(n) ? 'stm:MDUV380' : /MD-?9600/i.test(n) ? 'stm:MD9600'
    : /MD-?3[89]0/i.test(n) ? 'stm:MD380' : null;
  if (r) { $('radio').value = r; radioChanged(); }
  // Die eigene N8-Firmware bringt den freien N8-Vocoder mit und braucht keinen Hersteller-Codec
  if (/N8-DMR-RTX/i.test(n)) { state.offFile = null; $('off-file').textContent = 'nicht nötig – N8-DMR-RTX braucht keinen Codec'; }
}));

const STM_HINT = 'STM32-Bootloader: Gerät aus, PTT und die Taste darüber halten und einschalten (LED blinkt). '
  + 'Unter Windows einmalig den WinUSB-Treiber für „STM32 BOOTLOADER“ (0483:df11) mit Zadig installieren. '
  + 'Der Bootloader selbst wird nie überschrieben.';
const MK22_HINT = $('boot-hint').textContent;
function radioChanged() {
  const stm = $('radio').value.startsWith('stm:');
  $('card-official').classList.toggle('hidden', stm);
  $('fw-banner').hidden = stm; $('fw-banner-stm').hidden = !stm;
  $('boot-hint').textContent = stm ? STM_HINT : MK22_HINT;
}
$('radio').addEventListener('change', radioChanged);

$('btn-pick-off').addEventListener('click', () => run(async () => {
  const f = await dialog.open({ filters: [{ name: 'Offizielle Firmware', extensions: ['sgl'] }] });
  if (!f) return;
  state.offFile = f; setFile('off-file', f);
}));

$('btn-flash').addEventListener('click', () => run(async () => {
  const radio = $('radio').value;
  const ok = await dialog.confirm(`Firmware auf ${$('radio').selectedOptions[0].text} flashen?\nDas Gerät muss im Bootloader-Modus sein. Nicht trennen!`, { title: 'Firmware flashen', kind: 'warning' });
  if (!ok) return;
  if (radio.startsWith('stm:')) return invoke('flash_stm32', { radio: radio.slice(4), image: state.fwFile });
  return invoke('flash_firmware', { radio, image: state.fwFile, official: state.offFile });
}));

// ------------------------------------------------------------------ Start

// ------------------------------------------------------------------ Start (einfache Ansicht)

const ID_SOURCES = ['FreeRadioID', 'N8schicht', 'RadioID'];
function idSources() {
  const v = (state.settings.id_sources || 'FreeRadioID,N8schicht').split(',').map((x) => x.trim()).filter(Boolean);
  return v.filter((x) => ID_SOURCES.includes(x) && (x !== 'RadioID' || state.expert));
}
// Zonenname einer Frequenzliste (Zonen haben hoechstens 16 Zeichen, bei mehr als 80 Kanaelen Folgezonen)
function listZones(list) {
  const full = list.slice(0, 16), part = `${list.slice(0, 13)} `;
  return cp().zones.filter((z) => z.name === full || (z.name.startsWith(part) && /^\d+$/.test(z.name.slice(part.length))));
}
function homeLists() {
  const seen = new Map();
  state.presets.forEach((p) => seen.set(p.list, (seen.get(p.list) || 0) + 1));
  return [...seen.entries()];
}
const groupContacts = () => cp().contacts.filter((c) => c.call_type === 'group');

function renderHome() {
  if (!state.view) return;
  const ff = state.view.freifunk;
  $('ff-banner-home').classList.toggle('hidden', !ff);
  if (document.activeElement !== $('home-call')) $('home-call').value = cp().callsign;
  if (document.activeElement !== $('home-id')) $('home-id').value = cp().dmr_id || '';
  $('home-ch-count').textContent = cp().channels.length;
  $('home-lists').innerHTML = homeLists().map(([list, n]) => {
    const on = listZones(list).length > 0;
    const own = list.startsWith('Eigene: ');
    return `<button class="pill ${on ? 'on' : ''} ${own ? 'own' : ''}" data-list="${esc(list)}" title="${n} Kanäle">${on ? '✓ ' : ''}${esc(own ? list.slice(8) : list)}<small>${n}</small></button>`;
  }).join('') || '<span class="dim small">Frequenzlisten werden geladen …</span>';
  const tgs = groupContacts();
  $('home-tg-count').textContent = tgs.length;
  $('home-tg-mine').innerHTML = tgs.slice(0, 60).map((c) => `<span class="pill on small" data-n="${c.number}">${esc(c.name)} <small>${c.id}</small><button class="x" title="Entfernen">✕</button></span>`).join('')
    + (tgs.length > 60 ? `<span class="dim small">und ${tgs.length - 60} weitere</span>` : '')
    || '<span class="dim small">Noch keine Talkgroups. Oben suchen oder alle übernehmen.</span>';
  if (document.activeElement !== $('home-locator')) $('home-locator').value = state.settings.locator || '';
}

async function renderHomeIds() {
  const s = await invoke('id_stats');
  const by = { FreeRadioID: s.freeradioid, N8schicht: s.n8schicht || 0, RadioID: s.radioid };
  const src = idSources();
  document.querySelectorAll('#tab-home .src input').forEach((cb) => { cb.checked = src.includes(cb.dataset.src); });
  Object.entries(by).forEach(([k, n]) => { const el = $(`home-src-${k}`); if (el) el.textContent = n ? `${n.toLocaleString('de-DE')} IDs` : 'noch nicht geladen'; });
  const total = src.reduce((a, k) => a + (by[k] || 0), 0);
  $('home-id-count').textContent = total > 9999 ? `${Math.round(total / 1000)}k` : total;
  $('home-id-count').title = `${total.toLocaleString('de-DE')} DMR-IDs`;
}

$('home-lists').addEventListener('click', (e) => {
  const b = e.target.closest('button[data-list]'); if (!b) return;
  const list = b.dataset.list;
  run(async () => {
    const zones = listZones(list);
    if (zones.length) {
      const nums = new Set(zones.flatMap((z) => z.channels));
      const keep = new Set(cp().zones.filter((z) => !zones.includes(z)).flatMap((z) => z.channels));
      if (!await dialog.confirm(`„${list}“ wieder herausnehmen? Die ${nums.size} Kanäle dieser Liste werden gelöscht.`, { title: 'Liste herausnehmen' })) return;
      cp().zones = cp().zones.filter((z) => !zones.includes(z));
      cp().channels = cp().channels.filter((c) => !nums.has(c.number) || keep.has(c.number));
      await changed(true);
      return `„${list}“ herausgenommen`;
    }
    const tg = groupContacts()[0];
    const items = state.presets.filter((p) => p.list === list).map((p) => ({ name: p.name.slice(0, 16), rx_hz: p.rx_hz, tx_hz: p.tx_hz,
      mode: p.dmr ? 'dmr' : 'fm', tx_tone: p.tone, rx_only: p.rx_only, power: ffBand(p.tx_hz) ? 3 : 0, color_code: 1, timeslot: 1,
      contact: p.dmr && tg ? tg.number : 0 }));
    addChannels(items, list);
  });
});

let homeTgTimer = null;
$('home-tg-search').addEventListener('input', () => {
  clearTimeout(homeTgTimer);
  homeTgTimer = setTimeout(async () => {
    const q = $('home-tg-search').value.trim();
    if (!q) { $('home-tg-results').innerHTML = ''; return; }
    const have = new Set(groupContacts().map((c) => c.id));
    const list = await invoke('talkgroups', { query: q, limit: 40 });
    $('home-tg-results').innerHTML = list.map((t) => `<li data-id="${t.id}" data-name="${esc(t.name)}" class="${have.has(t.id) ? 'sel' : ''}"><span><b>${t.id}</b> · ${esc(t.name)}</span><span class="dim small">${have.has(t.id) ? 'schon drin' : '+ hinzufügen'}</span></li>`).join('')
      || '<li class="dim">Nichts gefunden. Unter „DMR-IDs“ einmal „Listen holen“.</li>';
  }, 200);
});
$('home-tg-results').addEventListener('click', (e) => {
  const li = e.target.closest('li[data-id]'); if (!li) return;
  addContact(li.dataset.name, +li.dataset.id, 'group');
  li.classList.add('sel'); li.lastElementChild.textContent = 'schon drin';
});
$('home-tg-mine').addEventListener('click', (e) => {
  const x = e.target.closest('button.x'); if (!x) return;
  const n = +x.parentElement.dataset.n;
  cp().contacts = cp().contacts.filter((c) => c.number !== n);
  cp().rx_groups.forEach((g) => { g.contacts = g.contacts.filter((c) => c !== n); });
  cp().channels.forEach((c) => { if (c.contact === n) c.contact = 0; });
  changed(true);
});
$('home-tg-all').addEventListener('click', () => run(async () => {
  const all = await invoke('talkgroups', { query: '', limit: 5000 });
  if (!all.length) return 'Noch keine Talkgroups geladen. Unter „DMR-IDs“ zuerst „Listen holen“.';
  const have = new Set(groupContacts().map((c) => c.id));
  const add = all.filter((t) => !have.has(t.id));
  const room = 1024 - cp().contacts.length;
  if (!await dialog.confirm(`${Math.min(add.length, room)} Talkgroups übernehmen?${add.length > room ? `\nEs passen nur ${room} von ${add.length} ins Gerät (1024 Kontakte).` : ''}`, { title: 'Talkgroups' })) return;
  let n = 0;
  for (const t of add) {
    const num = freeContactNumber(); if (!num) break;
    cp().contacts.push({ number: num, name: t.name.slice(0, 16), id: t.id, call_type: 'group', timeslot: 0 }); n++;
  }
  cp().contacts.sort((a, b) => a.number - b.number);
  await changed(true);
  return `${n} Talkgroups übernommen`;
}));
$('home-tg-clear').addEventListener('click', () => run(async () => {
  const tgs = groupContacts(); if (!tgs.length) return;
  if (!await dialog.confirm(`Alle ${tgs.length} Talkgroups aus dem Codeplug entfernen?`, { title: 'Talkgroups', kind: 'warning' })) return;
  const gone = new Set(tgs.map((c) => c.number));
  cp().contacts = cp().contacts.filter((c) => !gone.has(c.number));
  cp().rx_groups.forEach((g) => { g.contacts = g.contacts.filter((c) => !gone.has(c)); });
  cp().channels.forEach((c) => { if (gone.has(c.contact)) c.contact = 0; });
  await changed(true);
  return 'Talkgroups entfernt';
}));

document.querySelectorAll('#tab-home .src input').forEach((cb) => cb.addEventListener('change', () => run(async () => {
  const on = [...document.querySelectorAll('#tab-home .src input')].filter((x) => x.checked).map((x) => x.dataset.src);
  await invoke('set_setting', { key: 'id_sources', value: on.join(',') });
  await invoke('set_setting', { key: 'use_radioid', value: on.includes('RadioID') ? '1' : '' });
  state.settings.id_sources = on.join(','); state.settings.use_radioid = on.includes('RadioID') ? '1' : '';
  await renderHomeIds();
})));
$('home-update').addEventListener('click', () => $('btn-update').click());
$('home-write-ids').addEventListener('click', () => $('btn-write-ids').click());
$('home-read').addEventListener('click', () => $('btn-read').click());
$('home-write').addEventListener('click', () => $('btn-write').click());
$('home-call').addEventListener('input', (e) => { cp().callsign = e.target.value.toUpperCase().slice(0, 8); changed(); });
$('home-id').addEventListener('input', (e) => { cp().dmr_id = Math.max(0, Math.min(16777215, parseInt(e.target.value, 10) || 0)); changed(); });
$('home-locator').addEventListener('change', () => run(async () => {
  const v = $('home-locator').value.trim().toUpperCase();
  await invoke('set_setting', { key: 'locator', value: v });
  state.settings.locator = v; $('set-locator').value = v; $('home-locator').value = v;
}));
$('home-near').addEventListener('click', async () => {
  if (!state.settings.locator) { $('home-locator').focus(); return toast('Bitte zuerst deinen Locator eintragen', 'bad'); }
  $('btn-ch-rptr').click();
});

// Expertenmodus: alle Funktionen zeigen
function setExpert(on) {
  state.expert = on;
  document.body.classList.toggle('simple', !on);
  $('chip-expert').textContent = `Experte: ${on ? 'an' : 'aus'}`;
  $('chip-expert').classList.toggle('on', on);
  const active = document.querySelector('.tabs button.active');
  if (!on && active && active.classList.contains('expert')) document.querySelector('.tabs button[data-tab=home]').click();
}
$('chip-expert').addEventListener('click', () => run(async () => {
  setExpert(!state.expert);
  await invoke('set_setting', { key: 'expert', value: state.expert ? '1' : '' });
  await renderHomeIds();
}));

(async () => {
  try { $('app-version').textContent = await T.app.getVersion(); } catch (_) {}
  const radios = await invoke('radios');
  const stm = await invoke('stm_radios');
  $('radio').innerHTML = '<optgroup label="OpenGD77 (MK22)">' + radios.map((r) => `<option value="${r.id}">${esc(r.name)}</option>`).join('')
    + '</optgroup><optgroup label="STM32 – OpenRTX / OpenDM1701 (USB-DFU)">'
    + stm.map((r) => `<option value="stm:${r.id}">${esc(r.name)}</option>`).join('') + '</optgroup>';
  radioChanged();
  await loadBands().catch(() => {});
  await loadSettings().catch(() => {});
  setExpert(state.settings.expert === '1');
  state.presets = await invoke('presets').catch(() => []);
  setView(await invoke('get_codeplug'));
  renderHomeIds().catch(() => {});
  setBusy(false);
  searchTg().catch(() => {});
  scan().catch(() => {});
})();
