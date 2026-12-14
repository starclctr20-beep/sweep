(() => {
  'use strict';
  const $ = s => document.querySelector(s);
  const native = !!(window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.sweep);
  const GB = 1 << 30, MB = 1 << 20, KB = 1 << 10;

  const CAT = {
    cache:   { icon:'folder', color:'#4f46e5', risk:'safe' },
    dev:     { icon:'bolt',   color:'#0e9f6e', risk:'safe' },
    installer:{ icon:'box',   color:'#b45309', risk:'safe' },
    trash:   { icon:'trash',  color:'#7c7f8c', risk:'caution' },
    browser: { icon:'globe',  color:'#3b82f6', risk:'safe' },
    logs:    { icon:'doc',    color:'#6b7280', risk:'safe' },
    mail:    { icon:'mail',   color:'#8b5cf6', risk:'safe' },
    sim:     { icon:'phone',  color:'#10b981', risk:'safe' },
    appcache:{ icon:'folder', color:'#7c5cf0', risk:'safe' },
    applogs: { icon:'doc',    color:'#8b5cf6', risk:'safe' },
    iosbackup:{ icon:'phone', color:'#d97706', risk:'caution' },
    iosupdates:{ icon:'box',  color:'#d97706', risk:'caution' },
    archives:{ icon:'box',    color:'#b45309', risk:'caution' },
    simdata: { icon:'phone',  color:'#0e9f6e', risk:'caution' }
  };
  const ICONS = {
    folder:'<path d="M3 7a2 2 0 0 1 2-2h4l2 2h8a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2Z"/>',
    bolt:'<path d="M13 2 4 14h6l-1 8 9-12h-6l1-8Z"/>',
    box:'<path d="M4 8 12 4l8 4v8l-8 4-8-4Z"/><path d="M4 8l8 4 8-4M12 12v8"/>',
    trash:'<path d="M4 7h16M9 7V5h6v2M7 7l1 13h8l1-13"/>',
    globe:'<circle cx="12" cy="12" r="8.5"/><path d="M3.5 12h17M12 3.5c2.5 2.4 3.8 5.3 3.8 8.5S14.5 18.1 12 20.5c-2.5-2.4-3.8-5.3-3.8-8.5S9.5 5.9 12 3.5Z"/>',
    doc:'<path d="M7 3h7l4 4v14H7Z"/><path d="M14 3v4h4M10 12h6M10 16h6"/>',
    mail:'<rect x="3" y="5" width="18" height="14" rx="2"/><path d="m4 7 8 6 8-6"/>',
    phone:'<rect x="7" y="2.5" width="10" height="19" rx="2.5"/><path d="M10.5 18.5h3"/>',
    gear:'<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.9l.1.1-2.6 2.6-.1-.1a1.7 1.7 0 0 0-1.9-.3 1.7 1.7 0 0 0-1 1.5V21h-3.7v-.2a1.7 1.7 0 0 0-1.1-1.6 1.7 1.7 0 0 0-1.9.3l-.1.1-2.6-2.6.1-.1A1.7 1.7 0 0 0 4.6 15a1.7 1.7 0 0 0-1.5-1H3v-3.7h.2a1.7 1.7 0 0 0 1.6-1.1 1.7 1.7 0 0 0-.3-1.9l-.1-.1L7 4.6l.1.1a1.7 1.7 0 0 0 1.9.3A1.7 1.7 0 0 0 10 3.4V3h3.7v.2a1.7 1.7 0 0 0 1.1 1.6 1.7 1.7 0 0 0 1.9-.3l.1-.1 2.6 2.6-.1.1a1.7 1.7 0 0 0-.3 1.9 1.7 1.7 0 0 0 1.5 1H21V14h-.2a1.7 1.7 0 0 0-1.4 1Z"/>',
    chart:'<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
    file:'<path d="M6 3h8l4 4v14H6Z"/><path d="M14 3v4h4"/>',
    refresh:'<path d="M20 12a8 8 0 1 1-2.3-5.7"/><path d="M20 4v5h-5"/>',
    search:'<circle cx="11" cy="11" r="6.5"/><path d="m16 16 4.5 4.5"/>',
    undo:'<path d="M9 7 4 12l5 5"/><path d="M4 12h9a6 6 0 0 1 6 6"/>',
    eye:'<path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6S2 12 2 12Z"/><circle cx="12" cy="12" r="2.6"/>',
    external:'<path d="M14 4h6v6M20 4l-9 9"/><path d="M18 14v5H5V6h5"/>'
  };
  const icon = (name, color = '#4a4e5c', size = 16) =>
    `<svg viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="${color}" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">${ICONS[name] || ICONS.doc}</svg>`;

  const fmt = b => {
    b = Number(b) || 0;
    if (b >= GB) return (b / GB).toFixed(1) + ' GB';
    if (b >= MB) return (b / MB).toFixed(b >= 10 * MB ? 0 : 1).replace('.0','') + ' MB';
    if (b >= KB) return Math.round(b / KB) + ' KB';
    return b + ' B';
  };
  const GBf = b => (Number(b || 0) / GB).toFixed(1);
  const fmtParts = b => { const v = fmt(b); const i = v.lastIndexOf(' '); return { n: v.slice(0, i), u: v.slice(i + 1) }; };
  const pct = (a, b) => b > 0 ? Math.min(100, Math.round(a / b * 1000) / 10) : 0;
  const esc = s => String(s == null ? '' : s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const initials = n => (n || '?').trim().slice(0, 2).toUpperCase();
  const tint = n => {
    let h = 0; for (const c of (n || '')) h = (h * 31 + c.charCodeAt(0)) % 360;
    return `hsl(${h} 42% 42%)`;
  };
  const ago = ts => {
    if (!ts) return '未记录';
    const d = Date.now() / 1000 - ts;
    if (d < 86400) return '今天';
    if (d < 86400 * 30) return Math.floor(d / 86400) + ' 天前';
    return new Date(ts * 1000).toLocaleDateString('zh-CN');
  };

  // ---------- bridge ----------
  const pending = new Map();
  let seq = 0;
  function cmd(name, args = {}) {
    if (!native) return mock(name, args);
    return new Promise((resolve, reject) => {
      const id = String(++seq);
      pending.set(id, { resolve, reject });
      window.webkit.messageHandlers.sweep.postMessage({ id, cmd: name, args });
    });
  }
  window.Sweep = {
    _recv(msg) {
      if (msg.id) {
        const p = pending.get(msg.id); if (!p) return;
        pending.delete(msg.id);
        msg.ok ? p.resolve(msg.data) : p.reject(new Error(msg.error || '命令失败'));
      } else if (msg.event === 'progress') {
        onProgress(msg.data);
      }
    }
  };

  // ---------- state ----------
  const S = {
    route: 'overview', boot: null, settings: null, scan: null, scanning: false,
    apps: null, app: null, detail: null, leftSel: new Set(), sel: new Set(),
    space: null, big: null, threshold: GB, bsel: new Set(), groups: null,
    lsel: new Set(), live: 0, expanded: new Set(), setSection: 'scan', appPct: 0, appPhase: '', appsLoading: false,
    dupes: null, dupMode: 'files', dupSel: new Set(), dupLoading: false, dupSimilar: false
  };

  const navItems = [
    ['overview', '概览', 'chart'], ['clean', '智能清理', 'bolt'], ['uninstall', '卸载应用', 'trash'],
    ['space', '空间分析', 'chart'], ['dupes', '重复项', 'file'], ['bigfiles', '大文件', 'file']
  ];

  function renderNav() {
    $('#nav').innerHTML = navItems.map(([id, label]) =>
      `<button data-route="${id}" class="${S.route === id ? 'on' : ''}">${icon(id === 'overview' ? 'chart' : id === 'clean' ? 'bolt' : id === 'uninstall' ? 'trash' : id === 'space' ? 'chart' : 'file', S.route === id ? '#14161c' : '#565a68', 13)}${label}</button>`
    ).join('') + `<button data-route="settings" class="${S.route === 'settings' ? 'on' : ''}">${icon('gear', S.route === 'settings' ? '#14161c' : '#565a68', 13)}设置</button>`;
  }

  // ---------- boot ----------
  async function boot() {
    try {
      S.boot = await cmd('bootstrap');
      S.settings = S.boot.settings;
      S.threshold = S.settings.threshold || GB;
    } catch (e) {
      toast(e.message);
    }
    render();
    if (S.settings && S.settings.autoScan) startScan(true);
  }

  // ---------- scan ----------
  let overlayProgress = null;
  function onProgress(p) {
    S.live = p.bytes || S.live;
    const phases = { uninstall: '读取应用', space: '统计目录', bigfiles: '查找大文件', dupes: S.dupMode === 'photos' ? '重复照片' : '重复文件' };
    if (S.route && phases[S.route] === p.phase) {
      if (p.count > 1) S.loadPct = Math.max(S.loadPct || 0, ((p.index + 1) / p.count) * 0.96);
      if (p.path) S.loadPhase = (p.phase === '读取应用' ? '正在读取 ' : p.phase === '统计目录' ? '正在统计 ' : '正在扫描 ') + p.path;
      loadPaint();
    }
    if ($('#scanOverlay')) updateScan(p);
  }
  async function startScan(silent = false) {
    if (S.scanning) return;
    S.scanning = true; S.live = 0;
    if (!silent) showScan();
    try {
      const r = await cmd('scan');
      S.scan = r; S.sel.clear();
      r.categories.forEach(c => { if (c.risk === 'safe') S.sel.add(c.id); });
      cmd('appData').then(a => { S.appData = a; render(); }).catch(() => {});
    } catch (e) {
      toast(e.message || '扫描失败');
    } finally {
      S.scanning = false;
      hideScan();
      render();
    }
  }

  function showScan() {
    const o = $('#overlay');
    o.classList.remove('hidden');
    o.innerHTML = `<div class="panel" id="scanOverlay">
      <div class="kicker">SMART CLEAN · 扫描中</div>
      <h3 style="margin-top:10px">正在扫描，已找到</h3>
      <div class="big"><b id="scanBytes">0.0</b><i>GB</i></div>
      <p id="scanSub">准备中 · 本机扫描，不读取文件内容</p>
      <div class="prog"><i id="scanBar" style="width:2%"></i></div>
      <div class="pathline" id="scanPath">—</div>
      <div class="acts"><button class="btn ghost" data-cancel-scan>取消扫描</button></div>
    </div>`;
  }
  function updateScan(p) {
    const b = $('#scanBytes'); if (!b) return;
    b.textContent = GBf(S.live);
    $('#scanSub').textContent = `${p.phase || '扫描'} · 第 ${(p.index ?? 0) + 1}/${p.count || '?'} 项`;
    $('#scanPath').textContent = p.path || '—';
    const w = Math.max(2, pct((p.index ?? 0) + 0.6, p.count || 1));
    $('#scanBar').style.width = w + '%';
  }
  function hideScan() {
    const o = $('#overlay');
    if ($('#scanOverlay')) { o.classList.add('hidden'); o.innerHTML = ''; }
  }

  // ---------- helpers ----------
  function toast(msg) {
    const t = $('#toast');
    t.textContent = msg; t.classList.remove('hidden');
    clearTimeout(t._h); t._h = setTimeout(() => t.classList.add('hidden'), 2600);
  }
  function confirmModal({ title, body, ok = '确认', danger = false, onOk }) {
    const m = $('#modal');
    m.classList.remove('hidden');
    m.innerHTML = `<div class="mpanel">
      <h3>${esc(title)}</h3>
      <p>${body}</p>
      <div class="acts">
        <button class="btn ghost" data-modal-cancel>取消</button>
        <button class="btn ${danger ? 'primary' : 'primary'}" data-modal-ok>${esc(ok)}</button>
      </div>
    </div>`;
    m.querySelector('[data-modal-cancel]').onclick = () => m.classList.add('hidden');
    m.querySelector('[data-modal-ok]').onclick = () => { m.classList.add('hidden'); onOk(); };
  }
  function doneOverlay(r, label = '已释放') {
    const o = $('#overlay');
    o.classList.remove('hidden');
    o.innerHTML = `<div class="panel">
      <div class="kicker">CLEAN · 完成</div>
      <h3 style="margin-top:10px">${esc(label)}</h3>
      <div class="big"><b>${fmtParts(r.freed).n}</b><i>${fmtParts(r.freed).u}</i></div>
      <p>${r.count || 0} 项已移入废纸篓${r.permanent ? ' · 含永久删除，不可撤销' : ''} · 本机执行，没有上传</p>
      ${(r.errors && r.errors.length) ? `<div class="warn"><b>${r.errors.length} 项未能移动</b>${r.errors.slice(0, 3).map(e => `<div>${esc(e)}</div>`).join('')}${r.errors.length > 3 ? '<div>…</div>' : ''}<div class="loghint">诊断日志：~/Library/Logs/Sweep.log</div></div>` : ''}
      <div class="acts">
        ${(r.permanent || !r.count) ? '' : `<button class="btn ghost" data-undo="${esc(r.journalId || '')}">撤销本次</button>`}
        <button class="btn primary" data-close-overlay>完成</button>
      </div>
    </div>`;
  }

  window.SweepDebug = { doneOverlay, fmtParts, fmt };
  window.SweepGo = go;

  // ---------- overview ----------
  function adjustDisk(freed) {
    if (!freed) return;
    [S.scan && S.scan.disk, S.boot && S.boot.disk].forEach(d => {
      if (!d) return;
      d.used = Math.max(0, d.used - freed);
      d.free += freed;
    });
  }
  function applyCleanLocal(ids, freed) {
    if (S.scan) {
      const gone = S.scan.categories.filter(c => ids.includes(c.id));
      gone.forEach(c => {
        S.scan.totalBytes -= c.bytes;
        S.scan.files -= c.files;
        if (c.risk === 'safe') S.scan.safeBytes -= c.bytes; else S.scan.cautionBytes -= c.bytes;
        S.sel.delete(c.id);
      });
      S.scan.categories = S.scan.categories.filter(c => !ids.includes(c.id));
    }
    adjustDisk(freed);
    S.stale = false;
  }

  function overviewView() {
    const b = S.boot || { disk: { total: 0, used: 0, free: 0 }, permission: true };
    const disk = (S.scan && S.scan.disk) || b.disk;
    const cats = (S.scan && S.scan.categories) || [];
    const total = (S.scan && S.scan.totalBytes) || 0;
    const safe = (S.scan && S.scan.safeBytes) || 0;
    const caution = (S.scan && S.scan.cautionBytes) || 0;
    const trash = cats.find(c => c.id === 'trash');
    const last = (S.history && S.history[0]) || null;
    const sumCats = cats.reduce((a, c) => a + c.bytes, 0);
    const other = Math.max(0, disk.used - sumCats);

    const segs = cats.slice(0, 6).map(c => `<i style="width:${Math.max(1.5, pct(c.bytes, disk.used))}%;background:${CAT[c.id]?.color || '#7c7f8c'}"></i>`).join('')
      + `<i style="width:${Math.max(1.5, pct(other, disk.used))}%;background:rgba(20,22,32,.10)"></i>`;

    const shownCats = cats.slice(0, 6);
    const nTiles = shownCats.length;
    const cols = nTiles >= 6 ? 3 : (nTiles >= 4 ? 2 : 1);
    const rows = Math.max(1, Math.ceil(nTiles / cols));
    const tiles = shownCats.map(c => {
      const meta = CAT[c.id] || { color: '#7c7f8c', icon: 'doc' };
      const safeCat = c.risk === 'safe';
      return `<div class="tile">
        <div class="ti"><span class="ico" style="background:${meta.color}1a">${icon(meta.icon, meta.color)}</span>${esc(c.title)}</div>
        <div class="tk">${esc(c.subtitle || '')}</div>
        <div class="bar"><i style="width:${pct(c.bytes, total)}%;background:${meta.color}"></i></div>
        <div class="sz">${GBf(c.bytes)}<i>GB</i></div>
        <div class="foot">
          <span class="tag ${safeCat ? 'g' : 'a'}">${safeCat ? '安全' : '需确认'}</span>
          <button class="mini ${safeCat ? '' : 'gray'}" data-goto-clean="${c.id}">${safeCat ? '清理' : '查看'}</button>
        </div>
      </div>`;
    }).join('');

    const statusCard = `<div class="card status" style="grid-column:${cols + 1};grid-row:1/${rows + 1}">
      <div class="sh"><span>系统状态</span><span class="link" data-goto="settings">详情 ›</span></div>
      <div class="srow"><span>磁盘剩余</span><b>${fmt(disk.free)}</b></div>
      <div class="srow"><span>废纸篓</span><b>${trash ? fmt(trash.bytes) : '—'}</b></div>
      <div class="srow"><span>上次清理</span><b>${last ? last.date : '还没有'}</b></div>
      <div class="srow"><span>扫描文件</span><b>${S.scan ? S.scan.files.toLocaleString() : '—'}</b></div>
      <div class="srow"><span>完全磁盘访问</span><b class="${b.permission ? 'g' : ''}">${b.permission ? '已授权' : '未授权'}</b></div>
      <div class="srow"><span>本地运行</span><b>零遥测</b></div>
    </div>`;

    return `
      ${b.permission ? '' : `<div class="banner">部分目录需要「完全磁盘访问权限」才能统计完整。<span class="link" data-act="privacy">去授权</span></div>`}
      ${S.stale ? `<div class="banner">数据已变化，重新扫描后更新。<span class="link" data-act="rescan">重新扫描</span></div>` : ''}
      <div class="heroRow">
        <section class="hero">
          <div class="cap">可释放空间</div>
          <div class="num"><b>${GBf(total)}</b><span>GB</span></div>
          <div class="sub">${S.scan ? `${S.scan.files.toLocaleString()} 个文件 · ${cats.length} 类 · 预计 ${Math.max(1, Math.round(total / 4 / GB))} 分钟` : '还没有扫描，先看看能清多少'}</div>
          <div class="risk">
            <span class="pill green"><i class="dot"></i>安全 ${GBf(safe)} GB · ${cats.filter(c => c.risk === 'safe').length} 类</span>
            ${caution > 0 ? `<span class="pill amber"><i class="dot"></i>需确认 ${GBf(caution)} GB · ${cats.filter(c => c.risk !== 'safe').length} 类</span>` : ''}
            ${(S.appData && S.appData.total > 0) ? `<span class="pill amber" data-act="appdata" style="cursor:pointer"><i class="dot"></i>应用数据 ${GBf(S.appData.total)} GB · 只读查看 ›</span>` : ''}
          </div>
          <div class="act">
            <button class="btn primary" data-act="clean-safe">清理 ${GBf(safe)} GB 安全项</button>
            <button class="btn ghost" data-route="clean">查看明细</button>
            <button class="btn line" data-act="rescan">重新扫描</button>
          </div>
        </section>
        <section class="store">
          <div class="shead"><span>存储空间 ${GBf(disk.total)} GB</span><span>${GBf(disk.used)} GB 已使用 · 剩余 ${GBf(disk.free)} GB</span></div>
          <div class="seg">${segs}</div>
          <div class="legend">
            ${cats.slice(0, 4).map(c => `<div class="lg"><i style="background:${CAT[c.id]?.color || '#7c7f8c'}"></i>${esc(c.title)}<b>${GBf(c.bytes)} GB</b></div>`).join('')}
            <div class="lg"><i style="background:rgba(20,22,32,.16)"></i>其他<b>${GBf(other)} GB</b></div>
          </div>
        </section>
      </div>
      <div class="tiles" style="grid-template-columns:repeat(${cols},1fr) 288px;grid-template-rows:repeat(${rows},1fr)">
        ${tiles || `<div class="card empty" style="grid-column:1/${cols + 1}">还没有可清理的项目，点右上角重新扫描</div>`}
        ${statusCard}
      </div>
      <div class="footbar"><span>本地运行 · 零遥测 · 全部删除先移入废纸篓</span><span>规则库 2026.12.13${S.scan ? ` · 扫描耗时 ${(S.scan.elapsed || 0).toFixed(1)}s` : ''}</span></div>`;
  }

  // ---------- clean ----------
  function cleanView() {
    const cats = (S.scan && S.scan.categories) || [];
    const chosen = cats.filter(c => S.sel.has(c.id));
    const bytes = chosen.reduce((a, c) => a + c.bytes, 0);
    const hasTrash = chosen.some(c => c.id === 'trash');
    const rows = cats.map(c => {
      const meta = CAT[c.id] || { color: '#7c7f8c', icon: 'doc' };
      const on = S.sel.has(c.id);
      return `<div class="row ${on ? 'sel' : ''}" data-row-cat="${c.id}">
        <span class="chk ${on ? 'on' : ''}" data-toggle-cat="${c.id}"></span>
        <span class="ico" style="background:${meta.color}14">${icon(meta.icon, meta.color, 15)}</span>
        <div class="rowtxt"><b>${esc(c.title)}</b><span>${esc(c.subtitle || '')}</span></div>
        <span class="tag ${c.risk === 'safe' ? 'g' : 'a'}">${c.risk === 'safe' ? '安全' : '注意'}</span>
        <span class="bytes">${fmt(c.bytes)}</span>
        <span class="dim" style="font-size:9px;width:44px;text-align:right;color:var(--dim)">${c.files || 0} 项</span>
      </div>`;
    }).join('');

    return `
      <div class="pagehead">
        <div><div class="kicker">SMART CLEAN · 智能清理</div>
          <div class="num">${GBf(bytes)}<i>GB</i></div>
          <div class="meta">已选 ${chosen.length} 类 · ${S.scan ? `${S.scan.files.toLocaleString()} 个文件 · 扫描耗时 ${(S.scan.elapsed || 0).toFixed(1)}s` : '尚未扫描'}</div>
        </div>
        <div class="spacer"></div>
        <button class="btn ghost" data-act="select-all">全选</button>
        <button class="btn primary" data-act="clean-selected" ${bytes ? '' : 'disabled'}>清理 ${fmt(bytes)}</button>
      </div>
      <div style="display:grid;grid-template-columns:1fr 268px;gap:14px;flex:1;min-height:0">
        <div class="card list">
          <div class="lhead"><span>推荐</span><span>安全 ${cats.filter(c => c.risk === 'safe').length}</span><span>全部 ${cats.length}</span><span style="margin-left:auto">按占用排序</span></div>
          <div class="rows">${rows || `<div class="empty">没有可清理的项目</div>`}</div>
          <div class="foot"><span>${chosen.length} 类 · ${chosen.reduce((a, c) => a + (c.files || 0), 0)} 项</span><span style="margin-left:auto">全部移入废纸篓 · 30 天内可撤销</span></div>
        </div>
        <div class="card" style="padding:16px;display:flex;flex-direction:column">
          <div style="font-size:11.5px;font-weight:600">本次清理计划</div>
          <div class="srow"><span>将清理</span><b>${fmt(bytes)}</b></div>
          <div class="srow"><span>涉及</span><b>${chosen.length} 类 · ${chosen.reduce((a, c) => a + (c.files || 0), 0)} 个文件</b></div>
          <div class="srow"><span>去向</span><b>${hasTrash ? '废纸篓（含永久删除）' : '废纸篓'}</b></div>
          <div class="srow"><span>可还原</span><b>${hasTrash ? '部分不可' : (S.settings?.undoDays || 30) + ' 天'}</b></div>
          <div class="note">${hasTrash ? '废纸篓一旦清空不可恢复，请先确认里面没有要留的东西。' : '删除前会再次确认路径与大小；清理记录可在历史里查看。'}</div>
          <div style="margin-top:auto;padding-top:14px"><button class="btn primary" style="width:100%;justify-content:center" data-act="clean-selected" ${bytes ? '' : 'disabled'}>清理 ${fmt(bytes)}</button></div>
        </div>
      </div>`;
  }
  async function doClean() {
    const ids = Array.from(S.sel);
    if (!ids.length) return;
    const cats = S.scan.categories.filter(c => S.sel.has(c.id));
    const bytes = cats.reduce((a, c) => a + c.bytes, 0);
    const hasTrash = cats.some(c => c.id === 'trash');
    confirmModal({
      title: '确认清理',
      body: `将把 ${cats.length} 类、共 ${fmt(bytes)} 移入废纸篓。${hasTrash ? '<br><b style="color:#98520c">包含清空废纸篓，永久删除、不可撤销。</b>' : `<br>${S.settings?.undoDays || 30} 天内可以在清理历史里撤销。`}`,
      ok: '开始清理', danger: hasTrash,
      onOk: async () => {
        hideScan(); showBusy('正在清理');
        try {
          const r = await cmd('clean', { ids });
          hideScan();
          doneOverlay(r, '清理完成');
          applyCleanLocal(ids, r.freed || 0);
        } catch (e) { hideBusy(); toast(e.message); }
      }
    });
  }
  function showBusy(title, desc) {
    const o = $('#overlay'); o.classList.remove('hidden');
    o.innerHTML = `<div class="panel"><div class="kicker">PLEASE WAIT</div><h3 style="margin-top:10px"><span class="spinner"></span>${esc(title)}</h3><p>${esc(desc || '只读大小与元数据，完成后会自动返回。')}</p></div>`;
  }
  function hideBusy() {
    const o = $('#overlay');
    o.classList.add('hidden');
    o.innerHTML = '';
  }

  // ---------- uninstall ----------
  async function ensureApps() {
    if (S.apps || S.appsLoading) return;
    S.appsLoading = true;
    startLoad('uninstall');
    try {
      const r = await cmd('apps');
      S.apps = r.apps || [];
      stopLoad();
    } catch (e) {
      toast(e.message);
      stopLoad();
    } finally {
      S.appsLoading = false;
    }
    render();
  }
  function loadPaint() {
    const w = document.getElementById('loadWater'), pc = document.getElementById('loadPct');
    const v = Math.round((S.loadPct || 0) * 100);
    if (w) w.style.height = v + '%';
    if (pc) { pc.textContent = v + '%'; pc.classList.toggle('deep', v >= 45); }
    const ph = document.getElementById('loadPhase');
    if (ph && S.loadPhase) ph.textContent = S.loadPhase;
  }
  function startLoad(target) {
    S.loadTarget = target;
    if (S.loadTimer) return;
    S.loadPct = 0;
    S.loadPhase = target === 'uninstall' ? '正在读取 /Applications…' : target === 'space' ? '正在统计目录大小…' : target === 'dupes' ? '正在比对重复项…' : '正在扫描用户目录…';
    S.loadTimer = setInterval(() => {
      if (!document.getElementById('loadWater')) { clearInterval(S.loadTimer); S.loadTimer = null; return; }
      S.loadPct = Math.min(0.93, (S.loadPct || 0) + (0.93 - (S.loadPct || 0)) * 0.055);
      loadPaint();
    }, 240);
  }
  function stopLoad() {
    if (S.loadTimer) { clearInterval(S.loadTimer); S.loadTimer = null; }
    S.loadPct = 1; loadPaint();
  }
  function loadingView(title, sub) {
    return `<div class="empty orbload">
      <div class="orb">
        <div class="water" id="loadWater" style="height:${Math.round((S.loadPct || 0) * 100)}%"></div>
        <div class="orbring"></div>
        <div class="orbpct" id="loadPct">${Math.round((S.loadPct || 0) * 100)}%</div>
      </div>
      <b>${title}</b>
      <span id="loadPhase">${esc(S.loadPhase || sub || '')}</span>
      <span class="orbsub">只读取大小与元数据 · 不上传任何内容</span>
    </div>`;
  }

  function uninstallView() {
    if (!S.apps) {
      if (!S.appsLoading) setTimeout(ensureApps, 50);
      return loadingView('正在读取应用目录', '正在读取 /Applications…');
    }
    const q = (S.q || '').toLowerCase();
    const apps = S.apps.filter(a => !q || a.name.toLowerCase().includes(q) || a.bundleId.toLowerCase().includes(q));
    const rows = apps.map(a => `<div class="row ${S.app?.path === a.path ? 'sel' : ''}" data-app="${esc(a.path)}">
      ${a.icon ? `<img class="appicon" src="${a.icon}" alt="">` : `<span class="appbadge" style="width:28px;height:28px;border-radius:8px;background:${tint(a.name)};color:#fff;display:grid;place-items:center;font-size:9px;font-weight:700">${esc(initials(a.name))}</span>`}
      <div class="rowtxt"><b>${esc(a.name)}</b><span>${esc(a.bundleId)} · ${a.lastUsed ? ago(a.lastUsed) : '未使用记录'}</span></div>
      <span class="bytes">${fmt(a.bytes)}</span>
    </div>`).join('');
    return `
      <div class="pagehead">
        <div><div class="kicker">UNINSTALL · 卸载应用</div>
          <div class="num">${S.apps.length}<i>个应用 · 可回收 ${GBf(S.apps.reduce((a, x) => a + x.bytes, 0))} GB</i></div>
          <div class="meta">残留匹配 6 类依据 · 默认隐藏 Apple 系统应用</div>
        </div>
        <div class="spacer"></div>
        <button class="btn line" data-route="leftovers">历史残留 ›</button>
        <div style="display:flex;align-items:center;gap:8px;background:rgba(255,255,255,.6);border:1px solid rgba(255,255,255,.9);height:32px;border-radius:9px;padding:0 11px">
          ${icon('search','#6f7280',13)}<input id="appSearch" placeholder="搜索应用、Bundle ID" value="${esc(S.q || '')}" style="border:0;background:none;outline:0;font-size:10px;width:160px;color:var(--ink)">
        </div>
      </div>
      <div class="split">
        <div class="card list alist"><div class="rows">${rows || '<div class="empty">没有匹配的应用</div>'}</div><div class="foot"><span>共 ${apps.length} 个</span><span style="margin-left:auto">按大小排序</span></div></div>
        <div class="card detail" id="detail">${S.app ? appDetailHTML() : `<div class="empty">${icon('trash','#9a9daa',26)}<div>从左侧选择一个应用</div></div>`}</div>
      </div>`;
  }
  function appDetailHTML() {
    const a = S.app;
    const ls = S.detail || [];
    const selected = ls.filter(l => S.leftSel.has(l.path));
    return `<div class="dhead">
      ${a.icon ? `<img class="appicon lg" src="${a.icon}" alt="">` : `<div class="app" style="background:${tint(a.name)}">${esc(initials(a.name))}</div>`}
      <div style="flex:1;min-width:0"><h2>${esc(a.name)}</h2><p>${esc(a.bundleId)} · v${esc(a.version || '—')} · ${esc(a.path)}</p></div>
      <div style="text-align:right"><div style="font-size:19px;font-weight:600;font-variant-numeric:tabular-nums">${fmt(a.bytes)}</div><div style="font-size:8.5px;color:var(--dim)">应用本体</div></div>
    </div>
    <div class="dacts">
      <button class="btn primary" data-act="uninstall">卸载并清理残留</button>
      <button class="btn ghost" data-act="reveal" data-path="${esc(a.path)}">在 Finder 中显示</button>
      <button class="btn line" data-act="uninstall-app">仅移除应用</button>
      <button class="btn ghost" data-act="protect-app">加入保护</button>
    </div>
    <div class="sect">
      <div class="sh"><b>将删除 ${ls.length + 1} 项</b><span>先移入废纸篓</span></div>
      <div class="leftrow"><span class="chk on" style="opacity:.45"></span><div class="rowtxt"><b>${esc(a.name)}.app</b><span>${esc(a.path)}</span></div><span class="bytes">${fmt(a.bytes)}</span></div>
      ${ls.map(l => `<div class="leftrow ${l.protected ? 'prot' : ''}"><span class="chk ${!l.protected && S.leftSel.has(l.path) ? 'on' : ''}" ${l.protected ? '' : `data-left="${esc(l.path)}"`}></span><div class="rowtxt"><b>${esc(l.label)} ${l.protected ? '<span class="tg prot">受保护</span>' : l.risk === 'caution' ? '<span class="tg caution">需确认</span>' : '<span class="tg safe">安全</span>'}</b><span>${esc(l.reason || '')} · ${esc(l.path)}</span></div><span class="bytes">${fmt(l.bytes)}</span></div>`).join('')}
      <div class="sh" style="background:none;border-top:1px solid var(--line)"><span>已选 ${selected.length} 项残留</span><b>合计 ${fmt(a.bytes + selected.reduce((x, l) => x + l.bytes, 0))}</b></div>
    </div>
    <div class="note">云文档、账号与许可证不受影响；卸载后 30 天内可从「清理历史」恢复。</div>`;
  }
  async function selectApp(path) {
    S.app = S.apps.find(a => a.path === path) || null;
    S.detail = null; S.leftSel.clear(); render();
    if (!S.app) return;
    try {
      const r = await cmd('appDetail', { app: S.app });
      S.detail = r.leftovers || [];
      S.detail.forEach(l => { if (!l.protected && (l.risk || 'safe') !== 'caution') S.leftSel.add(l.path); });
    } catch (e) { toast(e.message); }
    render();
  }
  async function doUninstall(withLeftovers) {
    const a = S.app; if (!a) return;
    const leftovers = withLeftovers ? Array.from(S.leftSel) : [];
    let info = { count: 0, apps: [] };
    try { info = await cmd('running', { app: a }); } catch (e) {}
    const go = () => runUninstall(a, leftovers);
    if (info.count > 0) {
      const names = (info.apps || []).slice(0, 4).map(p => `${esc(p.name)}（PID ${p.pid}）`).join('、');
      confirmModal({
        title: `${a.name} 正在运行`,
        body: `检测到 ${info.count} 个相关进程：${names}。<br>继续会先退出应用再删除，<b>未保存的修改可能丢失</b>。`,
        ok: '退出并卸载',
        danger: true,
        onOk: go
      });
    } else {
      confirmModal({
        title: '卸载 ' + a.name,
        body: `应用与 ${leftovers.length} 项残留会被移入废纸篓，可在 30 天内撤销。`,
        ok: '卸载',
        onOk: go
      });
    }
  }

  async function runUninstall(a, leftovers) {
    showBusy('正在卸载');
    try {
      const r = await cmd('uninstall', { app: a, leftovers });
      hideBusy();
      if (r.running) { toast(r.errors && r.errors[0] ? r.errors[0] : '应用正在运行，请先退出'); render(); return; }
      const fail = !!(r.errors && r.errors.length);
      doneOverlay(r, (r.count === 0 && fail ? '未能卸载 · ' : (fail ? '部分完成 · ' : '已卸载 ')) + a.name);
      if (S.apps && a && a.id) S.apps = S.apps.filter(x => x.id !== a.id);
      if (S.apps && S.apps.length === 0) S.apps = [];
      S.app = null; S.detail = null;
      adjustDisk(r.freed || 0);
    } catch (e) { hideBusy(); toast(e.message); }
  }

  // ---------- leftovers ----------
  async function ensureLeftovers() {
    if (S.groups || S.leftLoading) return;
    S.leftLoading = true;
    try { const r = await cmd('leftovers'); S.groups = r.groups || [];
      if (!S.lselTouched) { S.lsel.clear(); S.groups.forEach(g => { if (g.risk !== 'caution') (g.items || []).forEach(it => S.lsel.add(it.path)); }); } }
    catch (e) { S.groups = []; S.leftErr = e.message; }
    S.leftLoading = false;
    render();
  }
  function leftoversView() {
    if (!S.groups) { setTimeout(ensureLeftovers, 50); return `<div class="empty"><span class="spinner"></span>正在对照已安装应用…</div>`; }
    if (S.leftErr) return `<div class="empty">读取失败：${esc(S.leftErr)}<br><span style="font-size:9px;color:var(--dim)">可尝试重新打开页面</span></div>`;
    const groups = [...S.groups].sort((a, b) => (b.bytes || 0) - (a.bytes || 0)).map((g, i) => {
      const open = S.expanded.has('g' + i);
      const risk = g.risk === 'caution';
      return `<div class="group">
        <div class="ghead" data-group="g${i}"><div class="gtxt"><span class="gname">${esc(g.title || g.name)}</span>${g.title ? `<span class="gsub">${esc(g.name)}</span>` : ''}</div><span class="tag ${risk ? 'a' : 'g'}">${risk ? '需确认' : '安全'}</span><span style="color:var(--dim);font-size:9px">${g.items.length} 项</span><span class="gmeta">${fmt(g.bytes)}</span></div>
        ${open ? `<div class="gitems">${g.items.map(it => `<div class="row"><span class="chk ${S.lsel.has(it.path) ? 'on' : ''}" data-lsel="${esc(it.path)}"></span><div class="rowtxt"><b>${esc(it.label)}</b><span>${esc(it.path)}</span></div><span class="bytes">${fmt(it.bytes)}</span></div>`).join('')}</div>` : ''}
      </div>`;
    }).join('');
    const sel = S.lsel.size;
    const bytes = (S.groups || []).flatMap(g => g.items).filter(i => S.lsel.has(i.path)).reduce((a, i) => a + i.bytes, 0);
    const total = (S.groups || []).reduce((a, g) => a + g.bytes, 0);
    const safe = (S.groups || []).filter(g => g.risk !== 'caution').flatMap(g => g.items || []);
    const safeB = safe.reduce((a, i) => a + i.bytes, 0);
    return `<div class="pagehead"><div><div class="kicker">HISTORY · 历史残留</div>
      <div class="num">${fmt(total)}<i>可清理</i></div>
      <div class="meta">这些是以前卸载后留下的文件（常见于直接把 App 拖进废纸篓）· ${(S.groups || []).length} 组 · ${(S.groups || []).reduce((a,g)=>a+(g.items||[]).length,0)} 项 · 只读大小与元数据</div></div>
      <div class="spacer"></div><button class="btn ghost" data-act="lsel-all">全选</button><button class="btn ghost" data-act="lsel-safe">只选安全项</button><button class="btn ghost" data-act="lsel-none">取消</button><button class="btn primary" data-act="safe-left" ${safe.length ? '' : 'disabled'}>清理安全项 · ${fmt(safeB)}</button>${sel && sel !== safe.length ? `<button class="btn ghost" data-act="trash-left">清理已选 ${sel} 项</button>` : ''}</div>
      <div class="card" style="flex:1;min-height:0;overflow:auto;padding:12px">${groups || '<div class="empty">没有发现历史残留</div>'}</div>`;
  }

  // ---------- space ----------
  async function ensureSpace() {
    if (S.space || S.spaceLoading) return;
    S.spaceLoading = true;
    startLoad('space');
    try { S.space = await cmd('space'); } catch (e) { toast(e.message); }
    stopLoad(); S.spaceLoading = false;
    render();
  }
  function spaceView() {
    if (!S.space) { if (!S.spaceLoading) setTimeout(ensureSpace, 50); return loadingView('正在统计目录大小', '逐个目录累计占用…'); }
    const sp = S.space, disk = sp.disk, used = disk.used;
    const cats = sp.categories || [];
    const max = Math.max(...(sp.folders || []).map(f => f.bytes), 1);
    return `<div class="pagehead"><div><div class="kicker">SPACE · 空间分析</div>
      <div class="num">${GBf(used)}<i>GB 已使用</i></div>
      <div class="meta">共 ${GBf(disk.total)} GB · 剩余 ${GBf(disk.free)} GB · 面积=占用</div></div>
      <div class="spacer"></div>
      <div style="display:flex;gap:16px">${cats.map(c => `<div style="font-size:9px;color:var(--muted)"><span style="display:inline-block;width:7px;height:7px;border-radius:2px;background:${catColor(c.cat)};margin-right:5px"></span>${esc(c.label)} ${GBf(c.bytes)} GB</div>`).join('')}</div></div>
      <div class="card" style="flex:1;min-height:0;display:flex;flex-direction:column">
        <div class="lhead"><b style="color:var(--ink);font-weight:600">按文件夹</b><span>${(sp.folders || []).length} 项 · 按占用排序</span></div>
        <div class="bars">${(sp.folders || []).map(f => `<div class="barrow">
          <div class="nm">${esc(f.label)}</div>
          <div class="bartrack"><i style="width:${Math.max(1, pct(f.bytes, max))}%;background:${catColor(f.cat)}"></i></div>
          <div class="sz">${fmt(f.bytes)}</div>
          <div class="pc">${pct(f.bytes, used)}%</div>
        </div>`).join('')}</div>
        <div class="foot"><span>只读取大小与元数据 · 不读内容</span><span style="margin-left:auto">统计耗时取决于目录大小</span></div>
      </div>`;
  }
  const catColor = c => ({ app: '#4f46e5', system: '#0e9f6e', doc: '#b45309', media: '#3b82f6', other: '#9a9daa' }[c] || '#9a9daa');

  // ---------- duplicates ----------
  async function ensureDupes(force = false) {
    if (!force && S.dupes && S.dupes.mode === S.dupMode && S.dupesSimilar === (S.dupMode === 'photos' && S.dupSimilar)) return;
    if (S.dupLoading) return;
    S.dupLoading = true;
    startLoad('dupes');
    try {
      S.dupes = await cmd('duplicates', { mode: S.dupMode, minSizeMB: 1, similar: S.dupMode === 'photos' && S.dupSimilar });
      S.dupesSimilar = S.dupMode === 'photos' && S.dupSimilar;
      S.dupSel = new Set();
      (S.dupes.groups || []).forEach(g => g.items.forEach(it => { if (!it.keep) S.dupSel.add(it.path); }));
    } catch (e) { toast(e.message); }
    stopLoad(); S.dupLoading = false;
    render();
  }
  function dupesView() {
    if (!S.dupes) { if (!S.dupLoading) setTimeout(() => ensureDupes(), 30); return loadingView(S.dupMode === 'photos' ? '正在查找重复照片' : '正在查找重复文件', '按大小 → 前缀 → 完整哈希逐级比对'); }
    const d = S.dupes, groups = d.groups || [];
    const sel = S.dupSel.size;
    const selB = groups.reduce((sum, g) => sum + g.items.reduce((s, it) => s + (it.keep ? 0 : (S.dupSel.has(it.path) ? it.bytes : 0)), 0), 0);
    const cards = groups.map((g, gi) => {
      const isPhoto = g.kind === 'photos';
      const rows = g.items.map(it => `<div class="duprow ${it.keep ? 'keep' : ''}">
        ${it.thumb ? `<img class="dthumb" src="data:image/jpeg;base64,${it.thumb}" alt="">` : `<span class="dico">${isPhoto ? icon('image','#3b82f6',14) : icon('file','#6f7280',14)}</span>`}
        <div class="dtx"><b>${esc(it.name)}</b><span>${esc(it.path)}${it.width ? ` · ${it.width}×${it.height}` : ''}</span></div>
        ${it.keep ? '<span class="tag keep">保留</span>' : `<span class="chk ${S.dupSel.has(it.path) ? 'on' : ''}" data-dup="${esc(it.path)}"></span>`}
        <span class="bytes">${fmt(it.bytes)}</span>
      </div>`).join('');
      return `<div class="card dupcard"><div class="duph"><b>${isPhoto ? (S.dupSimilar ? '相似照片' : '相同照片') : '相同文件'} · ${g.count} 份</b><span>${fmt(g.bytes)} 可释放</span></div>${rows}</div>`;
    }).join('');
    return `<div class="pagehead"><div><div class="kicker">DUPLICATES · 重复项</div>
      <div class="num">${groups.length}<i>组 · 可释放 ${fmt(d.totalBytes)}</i></div>
      <div class="meta">扫描 ${(d.files || 0).toLocaleString()} 个文件 · 耗时 ${(d.elapsed || 0).toFixed(1)}s · 每组默认保留 1 份</div></div>
      <div class="spacer"></div>
      <div class="tiers">${[['files','重复文件'],['photos','重复照片']].map(([k,l]) => `<span class="${S.dupMode === k ? 'on' : ''}" data-dupmode="${k}">${l}</span>`).join('')}</div>
      ${S.dupMode === 'photos' ? `<label class="check"><input type="checkbox" data-dupsimilar ${S.dupSimilar ? 'checked' : ''}> 包含相似照片 <em>beta</em></label>` : ''}
      <button class="btn ghost" data-act="dup-rescan">重新扫描</button></div>
      <div class="dupacts"><span class="pill g"><i class="dot"></i>已选 ${sel} 项 · ${fmt(selB)}</span><span class="spacer"></span>
        <button class="btn ghost" data-act="dup-keep">只留每组 1 份</button><button class="btn ghost" data-act="dup-none">取消选择</button>
        <button class="btn primary" data-act="dup-clean" ${sel ? '' : 'disabled'}>清理已选 ${sel} 项</button></div>
      <div class="duplist">${cards || `<div class="empty">没有发现${S.dupMode === 'photos' ? (S.dupSimilar ? '相似照片' : '重复照片') : '重复文件'}</div>`}</div>`;
  }

  // ---------- big files ----------
  async function ensureBig(force = false) {
    if (!force && S.big) return;
    if (S.bigLoading) return;
    S.bigLoading = true;
    startLoad('bigfiles');
    try { S.big = await cmd('bigFiles', { threshold: MB * 100 }); } catch (e) { toast(e.message); }
    stopLoad(); S.bigLoading = false;
    render();
    if (S.big && !S.big.meta) {
      const paths = (S.big.files || []).slice(0, 120).map(f => f.path);
      cmd('fileMeta', { paths }).then(r => { S.big.meta = r.meta || {}; S.big.icons = r.icons || {}; render(); }).catch(() => {});
    }
  }
  function bigType(f) {
    const n = (f.name || '').toLowerCase();
    if (/\.(iso|dmg|img|sparseimage|vmdk|qcow2|hdd)$/.test(n)) return '磁盘镜像';
    if (/\.(zip|rar|7z|tar|gz|bz2|xz|zst)$/.test(n)) return '压缩包';
    if (/\.(mp4|mov|mkv|avi|webm|m4v)$/.test(n)) return '视频';
    if (/\.(jpg|jpeg|png|heic|raw|psd|ai|tif|tiff)$/.test(n)) return '图片';
    if (/\.(pdf|doc|docx|xls|xlsx|ppt|pptx|pages|key|numbers|epub)$/.test(n)) return '文档';
    if (/\.(pkg|mpkg|exe|msi|app)$/.test(n)) return '安装包';
    if (/\.(vmwarevm|pvm|utm|vbox)$/.test(n)) return '虚拟机';
    if (/\.(db|sqlite|sqlite3|csv|parquet|bson|ndjson)$/.test(n)) return '数据';
    const m = n.match(/\.([a-z0-9]{1,8})$/);
    return m ? m[1].toUpperCase() : '无扩展名';
  }
  function iconSrc(key) {
    const m = (S.big && S.big.icons) || {};
    return key && m[key] ? 'data:image/png;base64,' + m[key] : '';
  }
  function metaOf(f) {
    return (f && S.big && S.big.meta && S.big.meta[f.path]) || {};
  }
  function appImg(f) {
    const m = metaOf(f); const src = iconSrc(m.appIcon);
    return src ? `<img class="appicon" src="${src}" alt="">` : `<span>${icon('folder', '#6f7280', 14)}</span>`;
  }
  function fileImg(f) {
    const m = metaOf(f); const src = iconSrc(m.fileIcon);
    return src ? `<img class="ficon" src="${src}" alt="">` : '';
  }
  function semanticLabel(p) {
    if (/xwechat_files|msg\/file|msg\/video/.test(p)) return '聊天文件';
    if (/\/Downloads/.test(p)) return '下载文件';
    if (/\/Library\/Caches/.test(p)) return '缓存';
    if (/\/Library\/Logs/.test(p)) return '日志';
    if (/\/Library\/Containers/.test(p)) return '容器数据';
    if (/\/Application Support/.test(p)) return '应用数据';
    if (/Parallels/.test(p)) return '虚拟机文件';
    return '用户数据';
  }
  function dirTitle(dir) {
    if (/xwechat_files/i.test(dir)) return '微信';
    if (/\/Library\/Parallels\//.test(dir)) return 'Parallels';
    if (/GoogleUpdater|\/Google\//.test(dir)) return 'Google';
    if (/\/Library\/Containers\//.test(dir)) {
      const b = (dir.match(/\/Library\/Containers\/([^/]+)/) || [])[1] || '';
      return b.split('.').filter(Boolean).slice(-1)[0].replace(/^./, s => s.toUpperCase());
    }
    const parts = dir.split('/').filter(Boolean);
    return parts[parts.length - 1] || '用户目录';
  }
  function bigView() {
    if (!S.big) { if (!S.bigLoading) setTimeout(ensureBig, 50); return loadingView('正在查找大文件', '扫描用户目录，筛出超过阈值的文件…'); }
    const all = (S.big.files || []).slice(0, 800).filter(f => f.bytes >= S.threshold);
    const typeCount = new Map();
    all.forEach(f => { const t = bigType(f); const o = typeCount.get(t) || { n: 0, bytes: 0 }; o.n++; o.bytes += f.bytes; typeCount.set(t, o); });
    const types = Array.from(typeCount.entries()).sort((a, b) => b[1].bytes - a[1].bytes).slice(0, 8);
    const active = S.btypes || new Set();
    const files = active.size ? all.filter(f => active.has(bigType(f))) : all;
    const map = new Map();
    files.forEach(f => {
      const g = map.get(f.dir) || { dir: f.dir, bytes: 0, items: [] };
      g.bytes += f.bytes; g.items.push(f); map.set(f.dir, g);
    });
    const groups = Array.from(map.values()).sort((a, b) => b.bytes - a.bytes);
    const total = files.reduce((a, f) => a + f.bytes, 0);
    const idx = { [GB]: '1 GB', [MB * 500]: '500 MB', [MB * 100]: '100 MB' };
    const sel = S.bsel.size, selBytes = all.filter(f => S.bsel.has(f.path)).reduce((a, f) => a + f.bytes, 0);
    const chips = types.map(([t, o]) => `<button class="thseg-item ${active.has(t) ? 'on' : ''}" data-btype="${esc(t)}">${esc(t)} <span>${o.n}</span></button>`).join('');
    return `<div class="pagehead"><div><div class="kicker">LARGE FILES · 大文件</div>
      <div class="num">${GBf(total)}<i style="margin-left:12px">GB · ${files.length} 个文件</i></div>
      <div class="meta">≥ ${idx[S.threshold] || '1 GB'} · 按扩展名自动分类 · 只读大小与元数据</div></div>
      <div class="spacer"></div>
      <div class="thseg">${Object.entries(idx).map(([v, l]) => `<button data-th="${v}" class="${S.threshold == v ? 'on' : ''}">≥ ${l}</button>`).join('')}</div>
      <button class="btn ghost" data-act="bsel-visible">全选可见</button>
      <button class="btn ghost" data-act="bsel-none">清空</button>
      <button class="btn primary" data-act="trash-big" ${sel ? '' : 'disabled'}>移到废纸篓 ${sel ? fmt(selBytes) : ''}</button></div>
      <div class="typebar"><span class="tlabel">类型</span>${chips || '<span class="tlabel">无</span>'}${active.size ? `<button class="linkbtn" data-act="btype-none">清除筛选</button>` : ''}</div>
      <div class="card" style="flex:1;min-height:0;overflow:auto;padding:12px 16px">${groups.map((g, i) => {
        const open = active.size ? true : S.expanded.has('b' + i);
        const rel = g.dir.replace(/^\/Users\/[^/]+/, '~');
        return `<div class="group">
          <div class="ghead" data-group="b${i}" title="${esc(g.dir)}"><span class="chev">${open ? '⌄' : '›'}</span>${appImg(g.items[0])}<div class="gtxt"><span class="gname">${esc(metaOf(g.items[0]).app || dirTitle(g.dir))}</span><span class="gsub">${esc(semanticLabel(rel))}</span></div><span style="color:var(--dim);font-size:9px">${g.items.length} 个文件</span><span class="gmeta">${fmt(g.bytes)}</span></div>
          ${open ? `<div class="gitems">${g.items.map(f => `<div class="row ${S.previewPath === f.path ? 'selrow' : ''}" data-prow="${esc(f.path)}" title="${esc(f.path)}"><span class="chk ${S.bsel.has(f.path) ? 'on' : ''}" data-bsel="${esc(f.path)}"></span>${fileImg(f)}<div class="rowtxt"><b>${esc(f.name)}</b><span>${esc(metaOf(f).app || semanticLabel(f.path))} · ${esc(bigType(f))}</span></div><span class="rowacts"><button class="ricon" data-quick="${esc(f.path)}" title="预览（空格）">${icon('eye','#6f7280',13)}</button><button class="ricon" data-reveal="${esc(f.path)}" title="在 Finder 中显示">${icon('folder','#6f7280',13)}</button><button class="ricon" data-openfile="${esc(f.path)}" title="用默认 App 打开">${icon('external','#6f7280',13)}</button></span><span style="font-size:9px;color:var(--dim);width:70px;text-align:right">${f.mtime ? new Date(f.mtime * 1000).toLocaleDateString('zh-CN') : ''}</span><span class="bytes">${fmt(f.bytes)}</span></div>`).join('')}</div>` : ''}
        </div>`;
      }).join('') || '<div class="empty">没有符合条件的大文件</div>'}</div>
      <div class="foot"><span>${sel} 项已选 · ${fmt(selBytes)}</span><span style="margin-left:auto">删除前会再次确认路径与大小</span></div>`;
  }

  // ---------- settings ----------
  function settingsView() {
    const st = S.settings || {};
    return `<div class="pagehead"><div><div class="kicker">SETTINGS · 设置</div><div class="num" style="font-size:30px">设置</div>
      <div class="meta">偏好只保存在本机 · 改动立即生效</div></div></div>
      <div class="setwrap">
        <div class="card setnav" style="padding:8px">
          ${[['scan','扫描与清理'],['safe','安全与撤销'],['rules','规则与排除'],['about','关于']].map(([k, l]) => `<div class="item ${S.setSection === k ? 'on' : ''}" data-setsec="${k}">${l}</div>`).join('')}
        </div>
        <div class="card" style="padding:2px 6px"><div class="setbody">
          ${S.setSection === 'scan' ? `
            <div class="group-t">扫描</div>
            ${setRow('启动时自动扫描', '打开 App 先跑一遍，结果只在本机', `<span class="sw ${st.autoScan ? 'on' : ''}" data-setting="autoScan"></span>`)}
            ${setRow('清理前显示确认清单', '逐项列出路径与大小，确认后才执行', `<span class="sw ${st.confirm ? 'on' : ''}" data-setting="confirm"></span>`)}
            ${setRow('卸载匹配强度', '严格：只按标识；增强：加名称与容器；深度：同 Team ID / 厂商推理（额外项默认不勾选）', `<div class="tiers">${[['strict','严格'],['enhanced','增强'],['deep','深度']].map(([k, l]) => `<span class="${(st.scanTier || 'enhanced') === k ? 'on' : ''}" data-tier="${k}">${l}</span>`).join('')}</div>`)}
            ${setRow('扫描范围', st.excluded?.length ? `已排除 ${st.excluded.length} 个目录` : '~/Library · /Applications · ~/Downloads', `<span class="tag g">本机</span>`)}
            ${setRow('Spotlight 证据（深度匹配）', '用 Spotlight 名称关联补充候选，一律标记为需确认，不会自动勾选', `<span class="sw ${st.spotlightEvidence !== false ? 'on' : ''}" data-setting="spotlightEvidence"></span>`)}
          ` : ''}
          ${S.setSection === 'safe' ? `
            <div class="group-t">安全与撤销</div>
            ${setRow('撤销窗口', '从清理历史恢复的时间范围', `<div class="stepper"><span data-step="-1">−</span><b>${st.undoDays || 30} 天</b><span data-step="1">+</span></div>`)}
            ${setRow('删除一律进废纸篓', '不做永久删除，除非清空废纸篓', `<span class="tag g">始终开启</span>`)}
            ${setRow('清理后保留记录', '路径、大小与规则，不记录文件内容', `<span class="sw on" style="opacity:.5"></span>`)}
          ` : ''}
          ${S.setSection === 'rules' ? `
            <div class="group-t">排除目录</div>
            ${(st.excluded || []).map(p => `<div class="pathrow"><span>${esc(p)}</span><span class="x" data-remove-ex="${esc(p)}">移除</span></div>`).join('') || '<div class="note" style="padding:8px 12px">还没有排除目录。项目目录、虚拟机镜像建议加进来。</div>'}
            <div style="padding:10px 12px"><button class="btn line" data-act="add-exclude">+ 添加目录</button></div>
            <div class="note" style="padding:0 12px 10px">排除目录优先级高于任何规则；系统保护目录不可添加。</div>
            <div class="group-t">保护列表（永不清理）</div>
            ${(st.protectedPaths || []).map(p => `<div class="pathrow"><span>${esc(p)}</span><span class="x" data-unprotect="${esc(p)}">移除</span></div>`).join('') || '<div class="note" style="padding:8px 12px">还没有受保护的目录。</div>'}
            <div style="padding:10px 12px"><button class="btn line" data-act="add-protect">+ 保护目录</button></div>
            ${(st.protectedBundles || []).map(b => `<div class="pathrow"><span>${esc(b)}</span><span class="x" data-unbundle="${esc(b)}">移除</span></div>`).join('') || '<div class="note" style="padding:8px 12px">还没有受保护的应用。</div>'}
            <div class="note" style="padding:0 12px 10px">受保护的应用、Bundle ID 或目录不会出现在卸载/清理结果里；可随时移除保护。</div>
          ` : ''}
          ${S.setSection === 'about' ? `
            <div class="group-t">关于</div>
            ${setRow('Sweep', '版本 ' + (S.boot?.settings?.version || '1.0.0') + ' · Apache-2.0', `<span class="tag n">个人非商用</span>`)}
            ${setRow('检查更新', '从 GitHub Releases 读取最新版本', `<button class="tbtn" data-check-update>检查</button>`)}
            ${setRow('完全磁盘访问', S.boot?.permission ? '已授权，扫描结果完整' : '未授权，部分目录会被跳过', `<button class="btn line" data-act="privacy">${S.boot?.permission ? '已开启' : '去授权'}</button>`)}
            ${setRow('本地运行', '零遥测、不上传、不读文件内容', `<span class="tag g">本机</span>`)}
          ` : ''}
        </div></div>
      </div>`;
  }
  const setRow = (t, d, right) => `<div class="setrow"><div class="tx"><div class="t">${esc(t)}</div><div class="d">${esc(d)}</div></div>${right}</div>`;

  // ---------- render ----------
  function render() {
    renderNav();
    const v = $('#view');
    if (S.route === 'overview') v.innerHTML = overviewView();
    else if (S.route === 'clean') v.innerHTML = cleanView();
    else if (S.route === 'uninstall') v.innerHTML = uninstallView();
    else if (S.route === 'leftovers') v.innerHTML = leftoversView();
    else if (S.route === 'space') v.innerHTML = spaceView();
    else if (S.route === 'dupes') v.innerHTML = dupesView();
    else if (S.route === 'bigfiles') v.innerHTML = bigView();
    else v.innerHTML = settingsView();
    if (S.scanning && !$('#scanOverlay') && S.route === 'overview') { /* silent scan */ }
  }

  function go(route) {
    if (route === 'clean' && S.sel.size === 0 && S.scan) S.scan.categories.forEach(c => { if (c.risk === 'safe') S.sel.add(c.id); });
    S.route = route; render();
    if (route === 'uninstall') ensureApps();
    if (route === 'leftovers') ensureLeftovers();
    if (route === 'space') ensureSpace();
    if (route === 'bigfiles') ensureBig();
    if (route === 'dupes') ensureDupes();
  }

  // ---------- events ----------
  document.addEventListener('click', async e => {
    const t = e.target.closest('[data-route],[data-toggle-cat],[data-goto-clean],[data-act],[data-app],[data-left],[data-group],[data-bsel],[data-lsel],[data-th],[data-btype],[data-prow],[data-quick],[data-reveal],[data-openfile],[data-setting],[data-step],[data-setsec],[data-remove-ex],[data-undo],[data-close-overlay],[data-cancel-scan],[data-check-update],[data-tier],[data-dup],[data-dupmode]');
    if (!t) return;
    if (t.dataset.route) return go(t.dataset.route);
    if (t.dataset.checkUpdate !== undefined) {
      t.disabled = true; t.textContent = '检查中…';
      try {
        const r = await cmd('checkUpdate');
        if (!r.ok) toast('检查更新失败：' + (r.error || '网络不可用'));
        else if (r.newer) { toast(`发现新版本 v${r.latest}，正在打开下载页`); await cmd('openURL', { url: r.url }); }
        else toast(`已是最新版本 v${r.current}`);
      } catch (e) { toast('检查更新失败：' + e.message); }
      t.disabled = false; t.textContent = '检查';
      return;
    }
    if (t.dataset.toggleCat) {
      const id = t.dataset.toggleCat;
      S.sel.has(id) ? S.sel.delete(id) : S.sel.add(id);
      return render();
    }
    if (t.dataset.gotoClean) {
      S.sel = new Set([t.dataset.gotoClean]);
      return go('clean');
    }
    if (t.dataset.group) {
      const k = t.dataset.group;
      S.expanded.has(k) ? S.expanded.delete(k) : S.expanded.add(k);
      return render();
    }
    if (t.dataset.btype) {
      S.btypes = S.btypes || new Set();
      const v = t.dataset.btype;
      S.btypes.has(v) ? S.btypes.delete(v) : S.btypes.add(v);
      render(); return;
    }
    if (t.dataset.quick) { cmd('quickLook', { paths: [t.dataset.quick] }); return; }
    if (t.dataset.openfile) { cmd('openFile', { path: t.dataset.openfile }); return; }
    if (t.dataset.prow) {
      S.previewPath = t.dataset.prow;
      document.querySelectorAll('.row.selrow').forEach(e => e.classList.remove('selrow'));
      t.classList.add('selrow');
      return;
    }
    if (t.dataset.bsel) {
      const p = t.dataset.bsel; S.bsel.has(p) ? S.bsel.delete(p) : S.bsel.add(p); return render();
    }
    if (t.dataset.lsel) {
      const p = t.dataset.lsel; S.lselTouched = true; S.lsel.has(p) ? S.lsel.delete(p) : S.lsel.add(p); return render();
    }
    if (t.dataset.left) {
      const p = t.dataset.left; S.leftSel.has(p) ? S.leftSel.delete(p) : S.leftSel.add(p); return render();
    }
    if (t.dataset.app) return selectApp(t.dataset.app);
    if (t.dataset.undo) {
      try { const r = await cmd('undo', { journalId: t.dataset.undo }); toast(`已恢复 ${r.restored || 0} 项`); }
      catch (err) { toast(err.message); }
      $('#overlay').classList.add('hidden'); S.stale = true; render(); return;
    }
    if (t.dataset.closeOverlay !== undefined) {
      const o = $('#overlay'); o.classList.add('hidden'); o.innerHTML = '';
      if (S.route === 'uninstall') { S.app = null; S.detail = null; }
      render();
      return;
    }
    if (t.dataset.cancelScan !== undefined) {
      await cmd('cancelScan'); toast('正在停止扫描'); return;
    }
    if (t.dataset.th) { S.threshold = Number(t.dataset.th); S.bsel.clear(); render(); return; }
    if (t.dataset.setting) {
      const k = t.dataset.setting;
      const patch = {}; patch[k] = !(S.settings[k]);
      const r = await cmd('settings', { patch }); S.settings = r.settings; if (r.disk) S.boot.disk = r.disk;
      return render();
    }
    if (t.dataset.step) {
      const d = Number(t.dataset.step);
      const v = Math.max(1, Math.min(90, (S.settings.undoDays || 30) + d * 5));
      const r = await cmd('settings', { patch: { undoDays: v } }); S.settings = r.settings; return render();
    }
    if (t.dataset.setsec) { S.setSection = t.dataset.setsec; return render(); }
    if (t.dataset.tier) {
      try { const r = await cmd('settings', { patch: { scanTier: t.dataset.tier } }); S.settings = r.settings; S.detail = null; if (S.app) { const p = S.app.path; S.app = null; selectApp(p); } }
      catch (e) { toast(e.message); }
      return render();
    }
    if (t.dataset.removeEx) {
      const r = await cmd('settings', { patch: { removeExcluded: t.dataset.removeEx } }); S.settings = r.settings; return render();
    }
    if (t.dataset.dupmode) { S.dupMode = t.dataset.dupmode; S.dupes = null; S.dupSel.clear(); render(); ensureDupes(true); return; }
    if (t.dataset.dup) { if (S.dupSel.has(t.dataset.dup)) S.dupSel.delete(t.dataset.dup); else S.dupSel.add(t.dataset.dup); return render(); }
    if (t.dataset.dupsimilar !== undefined) {
      S.dupSimilar = t.checked; S.dupes = null; ensureDupes(true); return;
    }
    if (t.dataset.act === 'appdata') {
      const apps = (S.appData && S.appData.apps) || [];
      const rows = apps.slice(0, 12).map(a => `<div style="display:flex;justify-content:space-between;gap:16px;padding:6px 0;border-top:1px solid rgba(24,28,44,.06)"><span>${esc(a.title)}</span><b>${fmt(a.bytes)}</b></div>`).join('');
      confirmModal({ title: '应用数据（只读）', ok: '知道了', body: `这些是 App 容器中的聊天记录、文档和数据库，不属于可安全重建的缓存，Sweep 不会把它们放入「安全项」。<br><br>${rows}${apps.length > 12 ? `<div style="color:var(--dim);padding-top:6px">另有 ${apps.length - 12} 个较小的应用</div>` : ''}<br>需要释放空间，请在 Finder 中自行确认，或使用应用内的清理功能。`, onOk: () => {} });
      return;
    }
    switch (t.dataset.act) {
      case 'clean-safe':
        S.sel = new Set(S.scan.categories.filter(c => c.risk === 'safe').map(c => c.id)); go('clean'); break;
      case 'select-all': {
        const cats = S.scan ? S.scan.categories : [];
        if (S.sel.size === cats.length) S.sel.clear(); else cats.forEach(c => S.sel.add(c.id));
        render(); break;
      }
      case 'clean-selected': doClean(); break;
      case 'uninstall': doUninstall(true); break;
      case 'uninstall-app': doUninstall(false); break;
      case 'reveal': cmd('reveal', { path: t.dataset.path }); break;
      case 'trash-big': {
        const paths = Array.from(S.bsel);
        confirmModal({ title: '移到废纸篓', body: `将把 ${paths.length} 个文件（${fmt(paths.reduce((a, p) => a + ((S.big.files.find(f => f.path === p) || {}).bytes || 0), 0))}）移入废纸篓，30 天内可撤销。`, ok: '移入废纸篓', onOk: async () => {
          showBusy('正在移动');
          try { const r = await cmd('trashPaths', { paths }); hideBusy(); doneOverlay(r, '已移入废纸篓'); S.big = null; S.bsel.clear(); }
          catch (err) { hideBusy(); toast(err.message); }
        }});
        break;
      }
      case 'lsel-safe': {
        S.lsel.clear();
        (S.groups || []).forEach(g => { if (g.risk !== 'caution') (g.items || []).forEach(it => S.lsel.add(it.path)); });
        render(); break;
      }
      case 'lsel-none': S.lselTouched = true; S.lsel.clear(); render(); break;
      case 'lsel-all': {
        S.lselTouched = true; S.lsel.clear();
        (S.groups || []).forEach(g => (g.items || []).forEach(it => S.lsel.add(it.path)));
        render(); break;
      }
      case 'safe-left': {
        const paths = (S.groups || []).filter(g => g.risk !== 'caution').flatMap(g => (g.items || []).map(it => it.path));
        if (!paths.length) return;
        confirmModal({ title: '清理安全项', body: `将把 ${paths.length} 项移入废纸篓，30 天内可撤销。`, ok: '清理', onOk: async () => {
          showBusy('正在清理');
          try { const r = await cmd('trashPaths', { paths }); hideBusy(); doneOverlay(r, '残留已清理'); S.groups = null; S.lsel.clear(); }
          catch (err) { hideBusy(); toast(err.message); }
        }});
        break;
      }
      case 'bsel-visible': {
        S.bsel.clear();
        const active = S.btypes || new Set();
        (S.big.files || []).forEach(f => { if (!active.size || active.has(bigType(f))) S.bsel.add(f.path); });
        render(); break;
      }
      case 'bsel-none': S.bsel.clear(); render(); break;
      case 'btype-none': S.btypes = new Set(); render(); break;
      case 'trash-left': {
        const paths = Array.from(S.lsel);
        if (!paths.length) return;
        confirmModal({ title: '清理残留', body: `将把 ${paths.length} 项移入废纸篓，30 天内可撤销。请确认这些不是仍在用的目录。`, ok: '清理', onOk: async () => {
          showBusy('正在清理');
          try { const r = await cmd('trashPaths', { paths }); hideBusy(); doneOverlay(r, '残留已清理'); S.groups = null; S.lsel.clear(); }
          catch (err) { hideBusy(); toast(err.message); }
        }});
        break;
      }
      case 'add-exclude': {
        const r = await cmd('pickFolder');
        if (r && r.path) { const s = await cmd('settings', { patch: { addExcluded: r.path } }); S.settings = s.settings; render(); }
        break;
      }
      case 'add-protect': {
        const r = await cmd('pickFolder');
        if (r && r.path) { const s2 = await cmd('settings', { patch: { addProtectedPath: r.path } }); S.settings = s2.settings; render(); }
        break;
      }
      case 'protect-app': {
        if (!S.app) return;
        const s2 = await cmd('settings', { patch: { addProtectedBundle: S.app.bundleId } });
        S.settings = s2.settings; S.app = null; S.detail = null; S.apps = null; toast('已加入保护列表'); render(); break;
      }
      case 'dup-keep': {
        S.dupSel = new Set();
        (S.dupes.groups || []).forEach(g => g.items.forEach(it => { if (!it.keep) S.dupSel.add(it.path); }));
        render(); break;
      }
      case 'dup-none': S.dupSel.clear(); render(); break;
      case 'dup-rescan': S.dupes = null; ensureDupes(true); break;
      case 'dup-clean': {
        const paths = Array.from(S.dupSel);
        if (!paths.length) return;
        confirmModal({ title: '清理重复项', body: `将把 ${paths.length} 项移入废纸篓，每组保留一份，30 天内可撤销。`, ok: '清理', onOk: async () => {
          showBusy('正在清理重复项');
          try { const r = await cmd('trashPaths', { paths }); hideBusy(); doneOverlay(r, '重复项已清理'); S.dupes = null; S.dupSel.clear(); ensureDupes(true); }
          catch (err) { hideBusy(); toast(err.message); }
        }});
        break;
      }
      case 'privacy': cmd('openPrivacy'); break;
      case 'refresh': startScan(); break;
      case 'rescan': startScan(); break;
    }
  });

  $('#btnRefresh').innerHTML = icon('refresh', '#4a4e5c', 14);
  $('#btnSettings').innerHTML = icon('gear', '#4a4e5c', 14);
  $('#btnRefresh').onclick = () => startScan();
  $('#btnSettings').onclick = () => go('settings');

  document.addEventListener('input', e => {
    if (e.target.id === 'appSearch') { S.q = e.target.value; render(); const el = $('#appSearch'); if (el) { el.focus(); el.setSelectionRange(el.value.length, el.value.length); } }
  });

  // ---------- mock (browser preview only) ----------
  function mock(name, args) {
    const D = window.__SWEEP_MOCK__ || {};
    const cats = [
      { id:'cache', title:'系统缓存', subtitle:'~/Library/Caches · 可重建的应用与系统缓存', risk:'safe', bytes:3.28*GB, files:12 },
      { id:'dev', title:'开发者缓存', subtitle:'DerivedData · npm · Homebrew', risk:'safe', bytes:3.12*GB, files:8 },
      { id:'installer', title:'旧安装包', subtitle:'~/Downloads 中 90 天前的 .dmg / .pkg', risk:'safe', bytes:1.90*GB, files:5 },
      { id:'trash', title:'废纸篓', subtitle:'所有卷 · 清空后不可恢复', risk:'caution', bytes:1.24*GB, files:1 },
      { id:'browser', title:'浏览器缓存', subtitle:'Safari / Chrome · 不影响登录状态', risk:'safe', bytes:0.906*GB, files:4 },
      { id:'logs', title:'日志与报告', subtitle:'~/Library/Logs · 保留最近 7 天', risk:'safe', bytes:0.812*GB, files:9 },
      { id:'mail', title:'邮件附件', subtitle:'Mail Downloads · 可重新下载', risk:'safe', bytes:0.64*GB, files:4 },
      { id:'sim', title:'模拟器缓存', subtitle:'不可用的 iOS 运行时与设备缓存', risk:'safe', bytes:0.48*GB, files:2 }
    ];
    const scanR = () => ({ categories: cats, totalBytes: 12.4*GB, safeBytes: 11.16*GB, cautionBytes: 1.24*GB, files: 45, elapsed: 6.4, permission: true,
      disk: { total: 512*GB, used: 318.6*GB, free: 193.4*GB } });
    const apps = [
      { path:'/Applications/Adobe Photoshop 2024.app', name:'Adobe Photoshop 2024', bundleId:'com.adobe.Photoshop', version:'25.9', bytes:4.2*GB, lastUsed: Date.now()/1000 - 86400*40 },
      { path:'/Applications/Adobe Premiere Pro 2024.app', name:'Adobe Premiere Pro 2024', bundleId:'com.adobe.PremierePro', version:'24.1', bytes:3.4*GB, lastUsed: Date.now()/1000 - 86400*120 },
      { path:'/Applications/IntelliJ IDEA.app', name:'IntelliJ IDEA', bundleId:'com.jetbrains.intellij', version:'2024.1', bytes:2.8*GB, lastUsed: Date.now()/1000 - 86400*3 },
      { path:'/Applications/Docker.app', name:'Docker Desktop', bundleId:'com.docker.docker', version:'4.29', bytes:1.86*GB, lastUsed: Date.now()/1000 - 86400*14 },
      { path:'/Applications/Visual Studio Code.app', name:'Visual Studio Code', bundleId:'com.microsoft.VSCode', version:'1.89', bytes:1.42*GB, lastUsed: Date.now()/1000 - 86400*3 },
      { path:'/Applications/Slack.app', name:'Slack', bundleId:'com.tinyspeck.slackmacgap', version:'4.39', bytes:486*MB, lastUsed: Date.now()/1000 - 3600 },
      { path:'/Applications/Figma.app', name:'Figma', bundleId:'com.figma.Desktop', version:'124.6', bytes:322*MB, lastUsed: Date.now()/1000 - 600 },
      { path:'/Applications/Notion.app', name:'Notion', bundleId:'notion.id', version:'4.2', bytes:312*MB, lastUsed: Date.now()/1000 - 600 },
      { path:'/Applications/Zoom.app', name:'Zoom', bundleId:'us.zoom.xos', version:'6.0', bytes:286*MB, lastUsed: Date.now()/1000 - 86400*30 }
    ];
    const leftovers = [
      { label:'Application Support', path:'~/Library/Application Support/Adobe', bytes:1.1*GB },
      { label:'Caches', path:'~/Library/Caches/com.adobe.Photoshop', bytes:860*MB },
      { label:'Containers', path:'~/Library/Containers/com.adobe.Photoshop', bytes:240*MB },
      { label:'Preferences', path:'~/Library/Preferences/com.adobe.Photoshop.plist', bytes:12*MB },
      { label:'LaunchAgents', path:'~/Library/LaunchAgents/com.adobe.Photoshop.plist', bytes:8*KB }
    ];
    const big = [
      { name:'Docker.raw', dir:'/Users/me/Library/Containers/com.docker.docker/Data/vms/0', bytes:14.2*GB, mtime: Date.now()/1000-86400 },
      { name:'Steam 游戏缓存', dir:'/Users/me/Library/Application Support/Steam/steamapps', bytes:8.6*GB, mtime: Date.now()/1000-86400*30 },
      { name:'Xcode_14.3.xip', dir:'/Users/me/Downloads', bytes:6.8*GB, mtime: Date.now()/1000-86400*120 },
      { name:'Final Cut 项目备份.zip', dir:'/Users/me/Movies/Projects/2026-06', bytes:4.2*GB, mtime: Date.now()/1000-86400*60 },
      { name:'Ubuntu.vmdk', dir:'/Users/me/VirtualMachines/Ubuntu', bytes:3.6*GB, mtime: Date.now()/1000-86400*90 },
      { name:'iOS 16.4 运行时', dir:'/Users/me/Library/Developer/CoreSimulator/Runtimes', bytes:2.4*GB, mtime: Date.now()/1000-86400*200 },
      { name:'Photoshop_2024.dmg', dir:'/Users/me/Downloads', bytes:1.6*GB, mtime: Date.now()/1000-86400*40 },
      { name:'录屏 2026-06.mov', dir:'/Users/me/Movies/Captures', bytes:1.3*GB, mtime: Date.now()/1000-86400*10 }
    ];
    const space = {
      folders: [
        { label:'~/Library', bytes:62.4*GB, cat:'system' }, { label:'/Applications', bytes:58.8*GB, cat:'app' },
        { label:'~/Documents', bytes:34.2*GB, cat:'doc' }, { label:'~/Pictures', bytes:28.6*GB, cat:'media' },
        { label:'~/Movies', bytes:24.1*GB, cat:'media' }, { label:'~/Downloads', bytes:12.6*GB, cat:'doc' },
        { label:'~/Music', bytes:9.8*GB, cat:'media' }
      ],
      categories: [
        { label:'应用', bytes:96.2*GB, cat:'app' }, { label:'系统', bytes:48.4*GB, cat:'system' },
        { label:'文档', bytes:88*GB, cat:'doc' }, { label:'媒体', bytes:86*GB, cat:'media' }
      ],
      disk: { total: 512*GB, used: 318.6*GB, free: 193.4*GB }
    };
    const settings = { autoScan: true, confirm: true, undoDays: 30, excluded: ['~/Projects/客户项目','~/VirtualMachines'], threshold: GB, version:'1.0.0', protectedPaths: ['~/Documents/重要项目'], protectedBundles: ['com.microsoft.Word'], spotlightEvidence: true };
    return new Promise((res, rej) => {
      if (name === 'bootstrap') return res({ settings, disk: { total:512*GB, used:318.6*GB, free:193.4*GB }, permission: true, home:'/Users/me' });
      if (name === 'scan') {
        let i = 0; const timer = setInterval(() => {
          i++; onProgress({ phase: ['系统缓存','开发者缓存','旧安装包','浏览器缓存'][i%4], path:'~/Library/Caches', index:i, count:8, bytes:i*1.6*GB });
          if (i >= 8) { clearInterval(timer); res(scanR()); }
        }, 120); return;
      }
      if (name === 'apps') return res({ apps });
      if (name === 'appDetail') return res({ leftovers });
      if (name === 'leftovers') return res({ groups: [{ name:'com.adobe.legacy', bytes:2.1*GB, items:[{ label:'Application Support', path:'~/Library/Application Support/Adobe Legacy', bytes:2.1*GB }] }] });
      if (name === 'space') return res(space);
      if (name === 'bigFiles') return res({ files: big, total: big.reduce((a,f)=>a+f.bytes,0), threshold: args.threshold });
      if (name === 'clean' || name === 'uninstall' || name === 'trashPaths') return res({ freed: name === 'clean' ? 11.2*GB : 6.42*GB, count: name === 'clean' ? 44 : 6, journalId: 'mock-1', permanent: false, errors: [] });
      if (name === 'undo') return res({ restored: 44, count: 44 });
      if (name === 'history') return res({ entries: [] });
      if (name === 'settings') {
        Object.assign(settings, args.patch || {});
        if (args.patch?.addExcluded) settings.excluded.push(args.patch.addExcluded);
        if (args.patch?.removeExcluded) settings.excluded = settings.excluded.filter(x => x !== args.patch.removeExcluded);
        if (args.patch?.addProtectedPath) settings.protectedPaths.push(args.patch.addProtectedPath);
        if (args.patch?.removeProtectedPath) settings.protectedPaths = settings.protectedPaths.filter(x => x !== args.patch.removeProtectedPath);
        if (args.patch?.addProtectedBundle) settings.protectedBundles.push(args.patch.addProtectedBundle);
        if (args.patch?.removeProtectedBundle) settings.protectedBundles = settings.protectedBundles.filter(x => x !== args.patch.removeProtectedBundle);
        return res({ settings, disk: { total:512*GB, used:318.6*GB, free:193.4*GB } });
      }
      if (name === 'pickFolder') return res({ path:'~/Projects/客户项目' });
      if (name === 'duplicates') return res({ groups: [], files: 0, totalBytes: 0, elapsed: 0.1, mode: args.mode });
      if (name === 'quickLook' || name === 'openFile' || name === 'reveal') return res({ ok: true });
      return res({});
    });
  }

  window.SweepDragState = function (on) {
    const el = document.getElementById('drop');
    if (el) el.classList.toggle('hidden', !on);
  };
  window.SweepDrop = async function (path) {
    try {
      const r = await cmd('appAtPath', { path });
      if (!r || !r.app || !r.app.path) { toast('这不是一个可识别的 App'); return; }
      S.route = 'uninstall'; S.apps = [r.app]; S.app = null; S.detail = null; S.leftSel.clear();
      await selectApp(r.app.path);
      S.apps = null; ensureApps();
    } catch (e) { toast('读取失败：' + e.message); }
  };

  document.addEventListener('keydown', e => {
    if (e.code === 'Space' && S.route === 'bigfiles' && S.previewPath && !e.metaKey && !e.ctrlKey) {
      e.preventDefault(); cmd('quickLook', { paths: [S.previewPath] });
    }
  });
  boot();
})();
