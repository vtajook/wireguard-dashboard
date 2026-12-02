/* Fair-use speed limit: settings window on the peers page.
   On = every user whose usage passed the threshold (e.g. 100 GB) is limited
   to a fixed speed. Off = nobody is limited. */
(() => {
  'use strict';
  const $ = (s, r = document) => r.querySelector(s);
  const toast = (m, t = 'info') => (window.showToast ? window.showToast(m, t) : console.log(m));
  const toLatin = (v) => String(v ?? '')
    .replace(/[۰-۹]/g, (d) => String('۰۱۲۳۴۵۶۷۸۹'.indexOf(d)))
    .replace(/[٠-٩]/g, (d) => String('٠١٢٣٤٥٦٧٨٩'.indexOf(d)))
    .replace(/[٫]/g, '.');

  async function api(path, opts = {}) {
    const r = await fetch(path, Object.assign({ credentials: 'same-origin', headers: { 'Content-Type': 'application/json', Accept: 'application/json' } }, opts));
    const j = await r.json().catch(() => ({}));
    if (!r.ok) throw new Error(j.detail || j.error || `HTTP ${r.status}`);
    return j;
  }

  function addButton() {
    const anchor = $('#wgp-single-user-btn') || $('#peer-filter-clear');
    if (!anchor || $('#wgp-fair-use-btn')) return !!anchor;
    const b = document.createElement('button');
    b.id = 'wgp-fair-use-btn';
    b.type = 'button';
    b.className = 'btn secondary';
    b.title = 'Limit the speed of users whose usage passed a limit (e.g. 100 GB)';
    b.innerHTML = '<i class="fas fa-gauge-simple" aria-hidden="true"></i><span>Speed limit</span>';
    b.addEventListener('click', openSettings);
    anchor.after(b);
    return true;
  }

  async function openSettings() {
    let data;
    try { data = await api('/api/fair_use'); } catch (e) { toast('Could not load settings: ' + e.message, 'error'); return; }
    const s = data.settings || {};
    const dlg = document.createElement('dialog');
    dlg.className = 'panel-dialog wgp-su-dialog';
    dlg.innerHTML = `
      <form method="dialog" class="wgp-su-form">
        <span class="panel-dialog-symbol" aria-hidden="true"><i class="fas fa-gauge-simple"></i></span>
        <h2>Fair-use speed limit</h2>
        <p class="wgp-su-help">When on, every user whose download passed the limit below is slowed down to the chosen speed. When off, nobody is limited. Checked every minute.</p>
        <p class="wgp-su-stats"><b>${Number(data.limited_now || 0)}</b> users limited right now</p>
        <label class="wgp-su-row"><input type="checkbox" name="enabled" ${s.enabled ? 'checked' : ''}> <span>Enabled (applies to all users)</span></label>
        <label class="wgp-su-field"><span>Limit after this much usage (GB)</span>
          <input name="threshold_gb" class="input" inputmode="decimal" list="wgp-fu-gb" value="${Number(s.threshold_gb || 100)}">
          <datalist id="wgp-fu-gb"><option value="50"><option value="100"><option value="150"><option value="200"><option value="300"><option value="500"></datalist></label>
        <label class="wgp-su-field"><span>How the limit counts</span>
          <select name="mode" class="input">
            <option value="monthly" ${s.mode !== 'plan' ? 'selected' : ''}>Per month: resets every 30 days from the start of the plan</option>
            <option value="plan" ${s.mode === 'plan' ? 'selected' : ''}>Whole plan: limit × months (3 months = 3 × limit)</option>
          </select></label>
        <label class="wgp-su-field"><span>Speed after the limit (Mbit/s)</span>
          <input name="rate_mbit" class="input" inputmode="decimal" list="wgp-fu-rate" value="${Number(s.rate_mbit || 10)}">
          <datalist id="wgp-fu-rate"><option value="2"><option value="5"><option value="10"><option value="20"></datalist></label>
        <div class="wgp-su-field wgp-fu-reset"><span>Reset usage now (one time)</span>
          <select name="reset_scope" class="input">
            <option value="unlimited">Users without a data limit (recommended)</option>
            <option value="all">All users (volume users get their full data again)</option>
          </select>
          <button type="button" class="btn secondary" data-reset><i class="fas fa-rotate-left" aria-hidden="true"></i><span>Reset usage now</span></button></div>
        <footer><button type="button" value="cancel" class="btn secondary" data-cancel>Cancel</button><button value="ok" class="btn">Save</button></footer>
      </form>`;
    document.body.appendChild(dlg);
    dlg.querySelector('[data-cancel]').addEventListener('click', () => dlg.close('cancel'));
    dlg.querySelector('[data-reset]').addEventListener('click', async () => {
      const scope = dlg.querySelector('[name=reset_scope]').value;
      const msg = scope === 'all'
        ? 'Reset the usage of ALL users to zero? Volume users get their full data again. This cannot be undone.'
        : 'Reset the usage of all users without a data limit to zero? Volume users are not touched. This cannot be undone.';
      const ok = window.wgConfirm
        ? await window.wgConfirm({ title: 'Reset usage', body: msg, okText: 'Reset usage now', danger: true })
        : window.confirm(msg);
      if (!ok) return;
      try {
        await api('/api/usage/reset_all', { method: 'POST', body: JSON.stringify({ scope }) });
        toast('Usage reset started; done within about 15 seconds.', 'success');
      } catch (e) { toast('Could not reset usage: ' + e.message, 'error'); }
    });
    dlg.returnValue = '';
    dlg.addEventListener('close', async () => {
      const ok = dlg.returnValue === 'ok';
      const f = dlg.querySelector('form');
      const body = {
        enabled: f.enabled.checked,
        threshold_gb: Number(toLatin(f.threshold_gb.value)),
        rate_mbit: Number(toLatin(f.rate_mbit.value)),
        mode: f.mode.value,
      };
      dlg.remove();
      if (!ok) return;
      if (!(body.threshold_gb > 0) || !(body.rate_mbit > 0)) { toast('Enter numbers for the limit and the speed.', 'error'); return; }
      try {
        const j = await api('/api/fair_use', { method: 'POST', body: JSON.stringify(body) });
        const st = j.settings || body;
        toast(st.enabled ? `Speed limit on: over ${st.threshold_gb} GB → ${st.rate_mbit} Mbit/s (applied within a minute)` : 'Speed limit off: limits are removed within a minute', 'success');
      } catch (e) { toast('Could not save: ' + e.message, 'error'); }
    });
    dlg.showModal();
  }

  let tries = 0;
  const t = setInterval(() => { if (addButton() || ++tries > 60) clearInterval(t); }, 500);
})();
