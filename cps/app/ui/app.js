// N8 OpenGD77 CPS – Oberflaeche
const T = window.__TAURI__;
const invoke = (cmd, args) => T.core.invoke(cmd, args);
const dialog = T.dialog;
const $ = (id) => document.getElementById(id);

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

const state = { cpFile: null, fwFile: null, offFile: null, busy: false };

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
  if (!busy) { refreshButtons(); $('progress').classList.add('hidden'); }
}

function refreshButtons() {
  $('btn-write').disabled = !state.cpFile;
  $('btn-flash').disabled = !state.fwFile;
  ['btn-scan', 'btn-read', 'btn-pick-cp', 'btn-pick-fw', 'btn-pick-off'].forEach((id) => ($(id).disabled = false));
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
}));

function showCodeplug(info) {
  $('cp-call').textContent = info.callsign || '–';
  $('cp-id').textContent = info.dmr_id || '–';
}

async function scan() {
  const d = await invoke('scan_devices');
  const cps = $('chip-cps');
  cps.textContent = d.cps_ports.length ? `CPS: ${d.cps_ports.join(', ')}` : 'CPS: kein Gerät';
  cps.className = `chip ${d.cps_ports.length ? 'ok' : ''}`;
  const boot = $('chip-boot');
  boot.textContent = `Bootloader: ${d.bootloader ?? '–'}`;
  boot.className = `chip ${d.bootloader ? 'warn' : ''}`;
  const sel = $('port');
  sel.innerHTML = '<option value="">automatisch</option>' + d.cps_ports.map((p) => `<option>${p}</option>`).join('');
}

$('btn-scan').addEventListener('click', () => run(scan));

$('btn-read').addEventListener('click', () => run(async () => {
  const out = await dialog.save({ defaultPath: 'codeplug.g77', filters: [{ name: 'Codeplug', extensions: ['g77'] }] });
  if (!out) return;
  const info = await invoke('read_codeplug', { port: $('port').value || null, out });
  showCodeplug(info);
  state.cpFile = out; setFile('cp-file', out);
  return 'Codeplug gelesen und gespeichert';
}));

$('btn-pick-cp').addEventListener('click', () => run(async () => {
  const f = await dialog.open({ filters: [{ name: 'Codeplug', extensions: ['g77', 'bin'] }] });
  if (!f) return;
  showCodeplug(await invoke('inspect_codeplug', { file: f }));
  state.cpFile = f; setFile('cp-file', f);
}));

$('btn-write').addEventListener('click', () => run(async () => {
  const ok = await dialog.confirm(`Codeplug „${state.cpFile}“ aufs Gerät schreiben?`, { title: 'Codeplug schreiben', kind: 'warning' });
  if (!ok) return;
  return invoke('write_codeplug', { port: $('port').value || null, file: state.cpFile });
}));

$('btn-pick-fw').addEventListener('click', () => run(async () => {
  const f = await dialog.open({ filters: [{ name: 'N8-Firmware', extensions: ['bin'] }] });
  if (!f) return;
  state.fwFile = f; setFile('fw-file', f);
  const r = /GD77s/i.test(f) ? 'GD77S' : /GD77/i.test(f) ? 'GD77' : /DM1801/i.test(f) ? 'DM1801' : /RD5R/i.test(f) ? 'RD5R' : null;
  if (r) $('radio').value = r;
}));

$('btn-pick-off').addEventListener('click', () => run(async () => {
  const f = await dialog.open({ filters: [{ name: 'Offizielle Firmware', extensions: ['sgl'] }] });
  if (!f) return;
  state.offFile = f; setFile('off-file', f);
}));

$('btn-flash').addEventListener('click', () => run(async () => {
  const radio = $('radio').value;
  const ok = await dialog.confirm(`Firmware auf ${$('radio').selectedOptions[0].text} flashen?\nDas Gerät muss im Bootloader-Modus sein. Nicht trennen!`, { title: 'Firmware flashen', kind: 'warning' });
  if (!ok) return;
  return invoke('flash_firmware', { radio, image: state.fwFile, official: state.offFile });
}));

(async () => {
  try { $('app-version').textContent = await T.app.getVersion(); } catch (_) {}
  const radios = await invoke('radios');
  $('radio').innerHTML = radios.map((r) => `<option value="${r.id}">${r.name}</option>`).join('');
  refreshButtons();
  scan().catch(() => {});
})();
