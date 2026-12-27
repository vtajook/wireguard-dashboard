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

  const esc = (v) => String(v ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));

  function limitedTable(rows, mode) {
    if (!rows.length) return '';
    const monthly = mode !== 'plan';
    const body = rows.map((r) => `<tr><td>${esc(r.name)}</td>
      <td>${esc(r.counted_gb)}</td><td>${esc(r.total_gb)}</td>
      <td>${monthly ? `${esc(r.month_no)} / ${esc(r.months)}` : esc(r.months)}</td><td>${esc(r.rate)}</td></tr>`).join('');
    return `<details class="wgp-fu-limited"><summary>Show limited users</summary>
      <div style="max-height:260px;overflow:auto"><table class="table" style="width:100%;font-size:.85em">
      <thead><tr><th>User</th><th>${monthly ? 'This month (GB)' : 'Counted (GB)'}</th><th>Total (GB)</th>
      <th>${monthly ? 'Month / plan months' : 'Plan months'}</th><th>Mbit/s</th></tr></thead>
      <tbody>${body}</tbody></table></div></details>`;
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
        <p class="wgp-su-help">When on, every user with an unlimited plan whose download passed the limit below is slowed down to the chosen speed. Users with a data (volume) plan are never limited. When off, nobody is limited. Checked every minute.</p>
        <p class="wgp-su-stats"><b>${Number(data.limited_now || 0)}</b> users limited right now</p>
        ${limitedTable(data.limited || [], s.mode)}
        <label class="wgp-su-row"><input type="checkbox" name="enabled" ${s.enabled ? 'checked' : ''}> <span>Enabled (applies to all users)</span></label>
        <div class="wgp-su-field"><span>Steps: after this usage (GB) → this speed (Mbit/s)</span>
          <div class="wgp-fu-tiers" data-tiers></div>
          <button type="button" class="btn secondary" data-add-tier><i class="fas fa-plus" aria-hidden="true"></i><span>Add step</span></button>
          <small class="wgp-su-help">The more a user downloads, the lower the speed. Example: 70 GB → 3, 100 GB → 2, 130 GB → 1.5. Decimals allowed (min 0.5).</small></div>
        <label class="wgp-su-field"><span>How the limit counts</span>
          <select name="mode" class="input">
            <option value="monthly" ${s.mode !== 'plan' ? 'selected' : ''}>Per month: resets every 30 days from the start of the plan</option>
            <option value="plan" ${s.mode === 'plan' ? 'selected' : ''}>Whole plan: limit × months (3 months = 3 × limit)</option>
          </select></label>
        <div class="wgp-su-field wgp-fu-reset"><span>Reset usage now (one time)</span>
          <select name="reset_scope" class="input">
            <option value="unlimited">Users without a data limit (recommended)</option>
            <option value="all">All users (volume users get their full data again)</option>
          </select>
          <button type="button" class="btn secondary" data-reset><i class="fas fa-rotate-left" aria-hidden="true"></i><span>Reset usage now</span></button></div>
        <footer><button type="button" value="cancel" class="btn secondary" data-cancel>Cancel</button><button value="ok" class="btn">Save</button></footer>
      </form>`;
    document.body.appendChild(dlg);
    const tierBox = dlg.querySelector('[data-tiers]');
    const addTier = (gb, mbit) => {
      if (tierBox.children.length >= 6) return;
      const row = document.createElement('div');
      row.className = 'wgp-fu-tier';
      row.style.cssText = 'display:flex;gap:6px;align-items:center;margin:4px 0';
      row.innerHTML = `<input class="input" data-gb inputmode="decimal" placeholder="GB" value="${gb ?? ''}" style="flex:1">
        <span aria-hidden="true">→</span>
        <input class="input" data-mbit inputmode="decimal" placeholder="Mbit/s" value="${mbit ?? ''}" style="flex:1">
        <button type="button" class="btn secondary" data-del-tier title="Remove" aria-label="Remove"><i class="fas fa-xmark" aria-hidden="true"></i></button>`;
      row.querySelector('[data-del-tier]').addEventListener('click', () => {
        if (tierBox.children.length > 1) row.remove();
      });
      tierBox.appendChild(row);
    };
    const tiers0 = Array.isArray(s.tiers) && s.tiers.length ? s.tiers : [{ gb: s.threshold_gb || 100, mbit: s.rate_mbit || 10 }];
    tiers0.forEach((t) => addTier(t.gb, t.mbit));
    dlg.querySelector('[data-add-tier]').addEventListener('click', () => addTier('', ''));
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
      const tiers = [...dlg.querySelectorAll('.wgp-fu-tier')].map((r) => ({
        gb: Number(toLatin(r.querySelector('[data-gb]').value)),
        mbit: Number(toLatin(r.querySelector('[data-mbit]').value)),
      })).filter((t) => t.gb > 0 || t.mbit > 0);
      const body = { enabled: f.enabled.checked, mode: f.mode.value, tiers };
      dlg.remove();
      if (!ok) return;
      if (!tiers.length || tiers.some((t) => !(t.gb > 0) || !(t.mbit >= 0.5))) {
        toast('Each step needs a usage (GB) and a speed of at least 0.5 Mbit/s.', 'error');
        return;
      }
      try {
        const j = await api('/api/fair_use', { method: 'POST', body: JSON.stringify(body) });
        const st = j.settings || body;
        const steps = (st.tiers || []).map((t) => `${t.gb} GB → ${t.mbit}`).join(', ');
        toast(st.enabled ? `Speed limit on: ${steps} Mbit/s (applied within a minute)` : 'Speed limit off: limits are removed within a minute', 'success');
      } catch (e) { toast('Could not save: ' + e.message, 'error'); }
    });
    dlg.showModal();
  }

  let tries = 0;
  const t = setInterval(() => { if (addButton() || ++tries > 60) clearInterval(t); }, 500);
})();
