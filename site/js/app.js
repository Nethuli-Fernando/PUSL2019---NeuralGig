/* =====================================================================
   Neural Gig - user interface (hash router, no framework)
   ===================================================================== */
(function () {
  const S = window.Store, CFG = window.APP_CONFIG;
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const root = document.getElementById("app");

  /* ------------------------------------------------------------ utils */
  const esc = v => v === null || v === undefined ? "" : String(v).replace(/[&<>"']/g, c => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]));
  const money = n => n === null || n === undefined ? "—" : "$" + Number(n).toLocaleString("en-US", { minimumFractionDigits: 0, maximumFractionDigits: 2 });
  const fdate = d => { if (!d) return "—"; const x = new Date(d.length === 10 ? d + "T00:00:00" : d); return x.toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric" }); };
  const initials = n => n.split(/\s+/).map(p => p[0]).slice(0, 2).join("").toUpperCase();
  const HUES = ["#8B6CFF", "#2DD4BF", "#F5B544", "#5AB0FF", "#F27FB2", "#7DD87F", "#FF9466", "#B9A7FF"];
  const avatar = (name, id, cls = "") => `<div class="avatar ${cls}" style="background:${HUES[id % HUES.length]}">${esc(initials(name))}</div>`;
  const stars = r => r === null || r === undefined ? `<span class="faint small">No ratings yet</span>` :
    `<span class="stars">${"★".repeat(Math.round(r))}${"☆".repeat(5 - Math.round(r))}</span> <span class="small">${Number(r).toFixed(2)}</span>`;
  const STATUS = { Open: "info", "In Progress": "warn", Completed: "good", Cancelled: "bad", Submitted: "info", Accepted: "good", Rejected: "bad", Withdrawn: "",
    Active: "warn", Paid: "good", Pending: "warn", Failed: "bad", "Under Review": "warn", Resolved: "good", Dismissed: "", Available: "good", Busy: "warn",
    Unavailable: "bad", Published: "good", Draft: "" };
  const badge = s => `<span class="badge ${STATUS[s] ?? ""}">${esc(s)}</span>`;
  const catName = id => S.category(id)?.CategoryName || "—";
  const COVERS = [["#8B6CFF", "#5AB0FF"], ["#2DD4BF", "#5AB0FF"], ["#F5B544", "#F27FB2"], ["#7DD87F", "#2DD4BF"], ["#F27FB2", "#8B6CFF"],
    ["#5AB0FF", "#2DD4BF"], ["#FF9466", "#F5B544"], ["#B9A7FF", "#F27FB2"], ["#2DD4BF", "#7DD87F"], ["#8B6CFF", "#F27FB2"]];

  function toast(msg, kind = "") {
    let box = $(".toasts"); if (!box) { box = document.createElement("div"); box.className = "toasts"; document.body.appendChild(box); }
    const t = document.createElement("div"); t.className = "toast " + kind; t.textContent = msg; box.appendChild(t);
    setTimeout(() => t.remove(), 3800);
  }
  function modal(html, { wide = false } = {}) {
    const o = document.createElement("div"); o.className = "overlay";
    o.innerHTML = `<div class="modal ${wide ? "wide" : ""}">${html}</div>`;
    document.body.appendChild(o);
    const close = () => o.remove();
    o.addEventListener("mousedown", e => { if (e.target === o) close(); });
    $$("[data-close]", o).forEach(b => b.onclick = close);
    return { el: o, close };
  }
  function confirmBox(msg, label = "Delete") {
    return new Promise(res => {
      const m = modal(`<h2>Are you sure?</h2><p class="muted">${esc(msg)}</p>
        <div class="row" style="justify-content:flex-end;margin-top:18px"><button class="btn ghost" data-close>Cancel</button><button class="btn danger" id="ok">${esc(label)}</button></div>`);
      $("#ok", m.el).onclick = () => { m.close(); res(true); };
      $$("[data-close]", m.el).forEach(b => b.addEventListener("click", () => res(false)));
    });
  }
  async function run(fn, okMsg) {
    try { await fn(); if (okMsg) toast(okMsg, "good"); render(); return true; }
    catch (e) { toast(e.userMessage || e.message, "bad"); return false; }
  }
  const formData = f => Object.fromEntries(new FormData(f).entries());
  const opt = (v, label, sel) => `<option value="${esc(v)}" ${String(sel) === String(v) ? "selected" : ""}>${esc(label)}</option>`;

  /* ------------------------------------------------------------ icons */
  const I = {
    dash: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><rect x="3" y="3" width="7" height="9" rx="2"/><rect x="14" y="3" width="7" height="5" rx="2"/><rect x="14" y="12" width="7" height="9" rx="2"/><rect x="3" y="16" width="7" height="5" rx="2"/></svg>',
    find: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/></svg>',
    port: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><rect x="3" y="7" width="18" height="13" rx="2"/><path d="M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M12 11v5M9.5 13.5h5"/></svg>',
    user: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="12" cy="8" r="4"/><path d="M4 21c1.5-4 4.5-6 8-6s6.5 2 8 6"/></svg>',
    proj: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M4 6h16M4 12h16M4 18h10"/></svg>',
    db: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><ellipse cx="12" cy="5" rx="8" ry="3"/><path d="M4 5v14c0 1.7 3.6 3 8 3s8-1.3 8-3V5M4 12c0 1.7 3.6 3 8 3s8-1.3 8-3"/></svg>',
    out: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M15 4h3a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-3M10 17l-5-5 5-5M5 12h11"/></svg>'
  };
  const GOOGLE_G = '<svg width="18" height="18" viewBox="0 0 48 48"><path fill="#FFC107" d="M43.6 20.5H42V20H24v8h11.3C33.7 32.7 29.2 36 24 36c-6.6 0-12-5.4-12-12s5.4-12 12-12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 12.9 4 4 12.9 4 24s8.9 20 20 20 20-8.9 20-20c0-1.3-.1-2.4-.4-3.5z"/><path fill="#FF3D00" d="m6.3 14.7 6.6 4.8C14.7 15.1 19 12 24 12c3.1 0 5.8 1.2 7.9 3.1l5.7-5.7C34 6.1 29.3 4 24 4 16.3 4 9.7 8.3 6.3 14.7z"/><path fill="#4CAF50" d="M24 44c5.2 0 9.9-2 13.4-5.2l-6.2-5.2C29.2 35.1 26.7 36 24 36c-5.2 0-9.6-3.3-11.3-8l-6.5 5C9.5 39.6 16.2 44 24 44z"/><path fill="#1976D2" d="M43.6 20.5H42V20H24v8h11.3c-.8 2.2-2.2 4.2-4.1 5.6l6.2 5.2C37 39.2 44 34 44 24c0-1.3-.1-2.4-.4-3.5z"/></svg>';

  /* ============================================================ AUTH */
  let authTab = "signin", signupRole = "Freelancer", googlePending = null;

  function renderAuth() {
    const d = S.db || window.SEED_DB;
    const nF = d.Freelancer.length, nP = d.Project.length, paid = d.Payment.filter(p => p.Status === "Paid").reduce((s, p) => s + p.Amount, 0);
    root.innerHTML = `
    <div class="auth">
      <section class="auth-hero"><div class="grid-bg"></div>
        <div class="brand"><div class="logo">N</div>Neural Gig</div>
        <div>
          <h1 class="hero-title">Hire the people who <em>build AI</em>, or get hired to build it.</h1>
          <p class="muted" style="max-width:480px;font-size:15px">Post machine learning, NLP, vision and generative AI projects, compare proposals, and pay freelancers in milestones, all in one place.</p>
        </div>
        <div class="hero-stats">
          <div><b>${nF}</b><span class="muted small">AI freelancers</span></div>
          <div><b>${nP}</b><span class="muted small">projects posted</span></div>
          <div><b>${money(paid)}</b><span class="muted small">paid out</span></div>
          <div><b>10</b><span class="muted small">AI categories</span></div>
        </div>
      </section>
      <section class="auth-panel"><div class="auth-card">
        <div class="brand" style="margin-bottom:8px"><div class="logo">N</div>Neural Gig</div>
        <div class="tabs"><button class="tab ${authTab === "signin" ? "active" : ""}" data-tab="signin">Sign in</button>
          <button class="tab ${authTab === "signup" ? "active" : ""}" data-tab="signup">Create account</button></div>
        <div id="authBody"></div>
      </div></section>
    </div>`;
    $$("[data-tab]").forEach(b => b.onclick = () => { authTab = b.dataset.tab; if (authTab === "signin") googlePending = null; renderAuth(); });
    authTab === "signin" ? renderSignin() : renderSignup();
  }

  function googleButton(holderId, text) {
    const holder = document.getElementById(holderId);
    if (CFG.GOOGLE_CLIENT_ID && window.google?.accounts?.id) {
      google.accounts.id.initialize({ client_id: CFG.GOOGLE_CLIENT_ID, callback: onGoogleCredential });
      google.accounts.id.renderButton(holder, { theme: "filled_black", size: "large", width: 400, text: text === "signup" ? "signup_with" : "signin_with", shape: "pill" });
    } else {
      holder.innerHTML = `<button class="btn google block" type="button">${GOOGLE_G} ${text === "signup" ? "Sign up" : "Continue"} with Google</button>`;
      holder.firstChild.onclick = demoGoogleChooser;
    }
  }
  function decodeJwt(t) { const p = t.split(".")[1].replace(/-/g, "+").replace(/_/g, "/"); return JSON.parse(decodeURIComponent(escape(atob(p)))); }
  async function onGoogleCredential(resp) {
    const p = decodeJwt(resp.credential);
    await handleGoogle({ email: p.email, given_name: p.given_name || p.name || "", family_name: p.family_name || "", credential: resp.credential });
  }
  async function handleGoogle(g) {
    try {
      const r = await S.loginGoogle(g);
      if (r.needsSignup) {
        googlePending = r.google || g; authTab = "signup"; renderAuth();
        toast("No Neural Gig account for that Google address yet. Finish your profile to join.");
      } else { location.hash = "#/dashboard"; render(); toast(`Welcome back, ${S.current().name}`, "good"); }
    } catch (e) { toast(e.userMessage || e.message, "bad"); }
  }
  async function demoGoogleChooser() {
    let accts;
    if (S.live) {
      try { accts = (await S.api("GET", "demo-accounts")).map(a => ({ a, name: a.Name, id: a.AccountID })); }
      catch (e) { toast("Google sign-in needs GOOGLE_CLIENT_ID in js/config.js, or ALLOW_DEMO_GOOGLE=true on the API server.", "bad"); return; }
    } else {
      accts = S.db.UserAccount.filter(a => a.AuthProvider === "Google").map(a => {
        const f = a.FreelancerID ? S.get("Freelancer", a.FreelancerID) : null, c = a.ClientID ? S.get("Client", a.ClientID) : null;
        return { a, name: f ? S.fullName(f) : c.ClientName, id: a.AccountID };
      });
    }
    const m = modal(`<div class="row" style="gap:10px;margin-bottom:6px">${GOOGLE_G}<h2 style="margin:0">Choose an account</h2></div>
      <p class="muted small">Demo Google sign-in. Add a Google client ID in <code>js/config.js</code> to use real Google accounts.</p>
      <div style="max-height:46vh;overflow:auto;margin:10px -6px">${accts.map(x => `<div class="acct" data-id="${x.id}">${avatar(x.name, x.id)}
        <div><div>${esc(x.name)} <span class="role faint">${x.a.AccountRole}</span></div><div class="muted small">${esc(x.a.Email)}</div></div></div>`).join("")}</div>
      <div class="divider">or use another Google account</div>
      <form id="newG" class="grid2"><input class="input" name="given" placeholder="First name" required><input class="input" name="family" placeholder="Last name" required>
        <input class="input" name="email" type="email" placeholder="name@gmail.com" required style="grid-column:1/-1"><button class="btn primary" style="grid-column:1/-1">Continue</button></form>`, { wide: true });
    $$(".acct", m.el).forEach(el => el.onclick = () => { const x = accts.find(v => v.id === +el.dataset.id); m.close(); handleGoogle({ email: x.a.Email }); });
    $("#newG", m.el).onsubmit = e => { e.preventDefault(); const f = formData(e.target); m.close(); handleGoogle({ email: f.email, given_name: f.given, family_name: f.family }); };
  }

  function renderSignin() {
    $("#authBody").innerHTML = `
      <h2>Welcome back</h2><p class="muted" style="margin-top:-4px">Freelancers, clients and admins all sign in here.</p>
      <div id="gbtn" style="margin-top:16px"></div>
      <div class="divider">or with email</div>
      <form id="loginForm">
        <div class="field"><label>Email</label><input class="input" name="email" type="email" required autocomplete="username"></div>
        <div class="field"><label>Password</label><input class="input" name="password" type="password" required autocomplete="current-password"></div>
        <button class="btn primary block">Sign in</button>
      </form>
      ${S.live ? "" : `<div class="demo-box"><b style="color:var(--text)">Demo accounts</b> · click to fill<br>
        <div class="pick" data-e="nethuli.fernando@neuralgig.com" data-p="Admin@2026">Admin: <code>nethuli.fernando@neuralgig.com</code> / <code>Admin@2026</code></div>
        <div class="pick" data-e="amara.diallo@dakarecom.com" data-p="Demo@2026">Client: <code>amara.diallo@dakarecom.com</code> / <code>Demo@2026</code></div>
        <div class="pick" data-e="henrik.lind@gmail.com" data-p="Demo@2026">Freelancer: <code>henrik.lind@gmail.com</code> / <code>Demo@2026</code></div>
        <div style="margin-top:4px">All other freelancers use <b>Continue with Google</b>. All 6 admins use <code>Admin@2026</code>.</div></div>`}`;
    googleButton("gbtn", "signin");
    $$(".pick").forEach(p => p.onclick = () => { $("[name=email]").value = p.dataset.e; $("[name=password]").value = p.dataset.p; });
    $("#loginForm").onsubmit = async e => {
      e.preventDefault(); const f = formData(e.target);
      try { await S.login(f.email, f.password); location.hash = "#/dashboard"; render(); toast(`Signed in as ${S.current().name}`, "good"); }
      catch (err) { toast(err.userMessage || err.message, "bad"); }
    };
  }

  function renderSignup() {
    const g = googlePending, isF = signupRole === "Freelancer";
    $("#authBody").innerHTML = `
      <h2>${isF ? "Apply as a freelancer" : "Register as a client"}</h2>
      <div class="seg"><span class="chip ${isF ? "on" : ""}" data-role="Freelancer">Freelancer applicant</span><span class="chip ${!isF ? "on" : ""}" data-role="Client">Client / organisation</span></div>
      ${g ? `<div class="banner">Signing up with Google as <b>${esc(g.email)}</b></div>` : `<div id="gbtn2"></div><div class="divider">or fill in the form</div>`}
      <form id="signupForm">
        ${isF ? `<div class="grid2"><div class="field"><label>First name</label><input class="input" name="FirstName" required value="${esc(g?.given_name || "")}"></div>
                 <div class="field"><label>Surname</label><input class="input" name="LastName" required value="${esc(g?.family_name || "")}"></div></div>`
              : `<div class="field"><label>Your name</label><input class="input" name="ClientName" required value="${esc(g ? `${g.given_name || ""} ${g.family_name || ""}`.trim() : "")}"></div>
                 <div class="field"><label>Organisation</label><input class="input" name="Organization" required></div>`}
        <div class="field"><label>Email</label><input class="input" name="Email" type="email" required value="${esc(g?.email || "")}" ${g ? "readonly" : ""}></div>
        ${isF ? `<div class="field"><label>Headline</label><input class="input" name="Headline" placeholder="e.g. Computer vision engineer"></div>
          <div class="grid3"><div class="field"><label>Country</label><input class="input" name="Country" required></div>
          <div class="field"><label>Rate (USD/h)</label><input class="input" name="HourlyRate" type="number" min="1" step="0.01" required></div>
          <div class="field"><label>Experience (yrs)</label><input class="input" name="ExperienceYears" type="number" min="0" value="0"></div></div>`
        : `<div class="grid3"><div class="field"><label>Contact no.</label><input class="input" name="ContactNo" required></div>
          <div class="field"><label>City</label><input class="input" name="City" required></div><div class="field"><label>Country</label><input class="input" name="Country" required></div></div>`}
        ${g ? "" : `<div class="field"><label>Password (min 8 characters)</label><input class="input" name="password" type="password" minlength="8" required autocomplete="new-password"></div>`}
        <button class="btn primary block">${isF ? "Submit application" : "Create client account"}</button>
      </form>`;
    $$("[data-role]").forEach(c => c.onclick = () => { signupRole = c.dataset.role; renderSignup(); });
    if (!g) googleButton("gbtn2", "signup");
    $("#signupForm").onsubmit = async e => {
      e.preventDefault(); const f = formData(e.target);
      try {
        await S.register(signupRole, f, g ? "Google" : "Email", f.password, g?.credential);
        googlePending = null; location.hash = signupRole === "Freelancer" ? "#/profile" : "#/dashboard"; render();
        toast(signupRole === "Freelancer" ? "Application received. Add your skills and portfolio next." : "Client account created.", "good");
      } catch (err) { toast(err.userMessage || err.message, "bad"); }
    };
  }

  /* ============================================================ SHELL */
  function shell(me, active, body) {
    const link = (h, ic, label) => `<a href="#/${h}" class="${active === h ? "active" : ""}">${I[ic]}${label}</a>`;
    root.innerHTML = `<div class="shell">
      <aside class="sidebar">
        <div class="brand"><div class="logo">N</div>Neural Gig</div>
        <nav class="nav">
          ${link("dashboard", "dash", "Dashboard")}
          ${link("find", "find", "Find Freelancer")}
          ${link("portfolio", "port", "Add Your Portfolio")}
          ${link("profile", "user", "My Profile")}
          ${link("projects", "proj", "Projects")}
          ${me.isAdmin ? `<div class="sect">Admin</div>${link("admin", "db", "Manage Database")}` : ""}
        </nav>
        <div class="side-foot">
          <div class="me">${avatar(me.name, me.AccountID)}<div style="min-width:0"><div style="font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${esc(me.name)}</div>
            <div class="role" style="color:${me.isAdmin ? "var(--teal)" : "var(--accent-ink)"}">${me.AccountRole}</div></div></div>
          <button class="btn ghost block sm" id="logout" style="margin-top:10px">${I.out.replace("<svg", '<svg width="16" height="16"')} Sign out</button>
        </div>
      </aside>
      <main class="main">${S.live ? `<div class="banner" style="border-color:rgba(45,212,191,.4);background:var(--teal-soft);color:var(--teal)">Connected to the live FreelanceDB database.</div>`
        : `<div class="banner">${S.offline ? "The live database is offline, so you are seeing demo data. Changes" : "Demo mode: changes"} are saved in this browser only. ${me.isAdmin ? `<a href="#" id="resetDemo">Reset demo data</a>` : ""}</div>`}${body}</main></div>`;
    $("#logout").onclick = () => { S.logout(); authTab = "signin"; location.hash = ""; render(); };
    const r = $("#resetDemo"); if (r) r.onclick = async e => { e.preventDefault(); if (await confirmBox("All changes made in this browser will be lost.", "Reset")) { S.resetDemo(); render(); toast("Demo data reset", "good"); } };
  }
  const tile = (k, v, s = "") => `<div class="tile"><div class="k">${k}</div><div class="v">${v}</div>${s ? `<div class="s">${s}</div>` : ""}</div>`;
  function table(cols, rows, empty = "Nothing here yet.") {
    if (!rows.length) return `<div class="table-wrap"><div class="empty">${empty}</div></div>`;
    return `<div class="table-wrap"><table><thead><tr>${cols.map(c => `<th class="${c.num ? "num" : ""}">${c.h}</th>`).join("")}</tr></thead>
      <tbody>${rows.map(r => `<tr>${cols.map(c => `<td class="${c.num ? "num" : ""}">${c.f(r)}</td>`).join("")}</tr>`).join("")}</tbody></table></div>`;
  }
  function barChart(points) {           // single series - no legend, hover tooltip, direct value labels
    const max = Math.max(...points.map(p => p.v), 1);
    return `<div class="bars">${points.map(p => `<div class="bar-col"><div class="bar-val">${money(p.v)}</div>
      <div class="bar" style="height:${Math.max(2, p.v / max * 140)}px" data-tip="${esc(p.label)}: ${money(p.v)} paid · ${p.n} payment${p.n === 1 ? "" : "s"}"></div></div>`).join("")}</div>
      <div class="bar-labels">${points.map(p => `<div>${esc(p.short)}</div>`).join("")}</div>`;
  }
  function bindTips() {
    let tip;
    $$("[data-tip]").forEach(el => {
      el.onmouseenter = () => { tip = document.createElement("div"); tip.className = "tip"; tip.textContent = el.dataset.tip; document.body.appendChild(tip); };
      el.onmousemove = e => { if (tip) { tip.style.left = e.clientX + 12 + "px"; tip.style.top = e.clientY - 34 + "px"; } };
      el.onmouseleave = () => { tip?.remove(); tip = null; };
    });
  }

  /* ============================================================ DASHBOARD */
  function dashboard(me) {
    if (me.isAdmin) return adminDashboard(me);
    return me.AccountRole === "Freelancer" ? freelancerDashboard(me) : clientDashboard(me);
  }
  function adminDashboard(me) {
    const d = S.db;
    const paid = d.Payment.filter(p => p.Status === "Paid");
    const revenue = paid.reduce((s, p) => s + p.Amount, 0);
    const outstanding = d.Assignment.filter(a => a.Status === "Active").reduce((s, a) => s + a.OutstandingAmount, 0);
    const openC = d.Complaint.filter(c => ["Open", "Under Review"].includes(c.Status)).length;
    const months = {}; paid.forEach(p => { const m = p.PaymentDate.slice(0, 7); months[m] = months[m] || { v: 0, n: 0 }; months[m].v += p.Amount; months[m].n++; });
    const pts = Object.keys(months).sort().map(m => { const dt = new Date(m + "-01T00:00:00"); return { label: dt.toLocaleDateString("en-GB", { month: "long", year: "numeric" }), short: dt.toLocaleDateString("en-GB", { month: "short", year: "2-digit" }), ...months[m] }; });
    const top = d.Freelancer.map(f => ({ f, earned: d.Assignment.filter(a => a.FreelancerID === f.FreelancerID).reduce((s, a) => s + a.AmountPaid, 0) }))
      .filter(x => x.earned > 0).sort((a, b) => b.earned - a.earned).slice(0, 6);
    const body = `
      <div class="page-head"><div><h1>Platform overview</h1><p>Signed in as ${esc(me.profile.FullName)} · ${esc(me.profile.Role)} since ${fdate(me.profile.CreatedDate)}</p></div>
        <a class="btn primary" href="#/admin">${I.db.replace("<svg", '<svg width="16" height="16"')} Manage database</a></div>
      <div class="tiles">
        ${tile("Freelancers", d.Freelancer.length, `${d.Freelancer.filter(f => f.Availability === "Available").length} available now`)}
        ${tile("Clients", d.Client.length, `${new Set(d.Project.map(p => p.ClientID)).size} have posted projects`)}
        ${tile("Projects", d.Project.length, `${d.Project.filter(p => p.Status === "Open").length} open · ${d.Project.filter(p => p.Status === "In Progress").length} in progress`)}
        ${tile("Paid to freelancers", money(revenue), `platform fee ${money(paid.reduce((s, p) => s + S.platformFee(p.Amount), 0))}`)}
        ${tile("Outstanding", money(outstanding), "on active assignments")}
        ${tile("Open complaints", openC, `${d.Complaint.length} in total`)}
      </div>
      <div class="cols">
        <div class="card"><div class="card-head"><h2>Payments made per month</h2><span class="muted small">Paid payments only</span></div>${pts.length ? barChart(pts) : '<div class="empty">No payments yet.</div>'}</div>
        <div class="card"><div class="card-head"><h2>Top earning freelancers</h2></div>
          ${table([{ h: "Freelancer", f: x => `<a href="#/freelancer/${x.f.FreelancerID}">${esc(S.fullName(x.f))}</a>` }, { h: "Rating", f: x => stars(x.f.AvgRating) }, { h: "Earned", num: 1, f: x => money(x.earned) }], top)}</div>
      </div>
      <div class="card" style="margin-top:16px"><div class="card-head"><h2>Complaints &amp; disputes</h2><span class="muted small">Change the status to handle a complaint</span></div>
        ${table([
          { h: "#", f: c => c.ComplaintID }, { h: "Project", f: c => esc(S.get("Project", c.ProjectID).Title) },
          { h: "Raised by", f: c => c.ClientID ? `${esc(S.get("Client", c.ClientID).ClientName)} <span class="faint small">client</span>` : `${esc(S.fullName(S.get("Freelancer", c.FreelancerID)))} <span class="faint small">freelancer</span>` },
          { h: "Subject", f: c => `<b>${esc(c.Subject)}</b><div class="muted small">${esc(c.Details)}</div>` },
          { h: "Handled by", f: c => c.HandledByAdminID ? esc(S.get("AdminStaff", c.HandledByAdminID).FullName) : '<span class="faint">Unassigned</span>' },
          { h: "Created", f: c => fdate(c.CreatedDate) },
          { h: "Status", f: c => `<select class="input" data-complaint="${c.ComplaintID}" style="padding:5px 8px;min-width:130px">${["Open", "Under Review", "Resolved", "Dismissed"].map(s => opt(s, s, c.Status)).join("")}</select>` }
        ], [...d.Complaint].sort((a, b) => ["Open", "Under Review", "Resolved", "Dismissed"].indexOf(a.Status) - ["Open", "Under Review", "Resolved", "Dismissed"].indexOf(b.Status)))}</div>
      <div class="card"><div class="card-head"><h2>Payment summary by assignment</h2><span class="muted small">vw_ProjectPaymentSummary</span></div>
        ${table([{ h: "Project", f: a => esc(S.get("Project", a.ProjectID).Title) }, { h: "Freelancer", f: a => esc(S.fullName(S.get("Freelancer", a.FreelancerID))) },
          { h: "Status", f: a => badge(a.Status) }, { h: "Agreed", num: 1, f: a => money(a.AgreedAmount) }, { h: "Paid", num: 1, f: a => money(a.AmountPaid) },
          { h: "Outstanding", num: 1, f: a => money(a.OutstandingAmount) }, { h: "Fee", num: 1, f: a => money(S.platformFee(a.AgreedAmount)) }], d.Assignment)}</div>`;
    shell(me, "dashboard", body);
    bindTips();
    $$("[data-complaint]").forEach(s => s.onchange = () => run(() => S.updateComplaint(+s.dataset.complaint, s.value, me.AdminID), "Complaint updated"));
  }

  function freelancerDashboard(me) {
    const d = S.db, fid = me.FreelancerID, f = me.profile;
    const mine = d.Assignment.filter(a => a.FreelancerID === fid);
    const props = d.Proposal.filter(p => p.FreelancerID === fid);
    const open = d.Project.filter(p => p.Status === "Open" && !props.some(x => x.ProjectID === p.ProjectID))
      .map(p => ({ p, m: S.skillMatch(fid, p.ProjectID) })).sort((a, b) => b.m - a.m).slice(0, 6);
    const body = `
      <div class="page-head"><div><h1>Hi ${esc(f.FirstName)}</h1><p>${esc(f.Headline || "Freelancer")} · ${badge(f.Availability)}</p></div>
        <a class="btn primary" href="#/portfolio">${I.port.replace("<svg", '<svg width="16" height="16"')} Add to portfolio</a></div>
      <div class="tiles">
        ${tile("Active projects", mine.filter(a => a.Status === "Active").length)}
        ${tile("Total earned", money(mine.reduce((s, a) => s + a.AmountPaid, 0)))}
        ${tile("Still owed to you", money(mine.filter(a => a.Status === "Active").reduce((s, a) => s + a.OutstandingAmount, 0)))}
        ${tile("Client rating", f.AvgRating ? Number(f.AvgRating).toFixed(2) + " ★" : "—", `${d.Review.filter(r => r.ReviewerRole === "Client" && mine.some(a => a.AssignmentID === r.AssignmentID)).length} reviews`)}
        ${tile("Proposals sent", props.length, `${props.filter(p => p.Status === "Accepted").length} accepted`)}
      </div>
      <div class="card"><div class="card-head"><h2>My assignments</h2></div>
        ${table([{ h: "Project", f: a => esc(S.get("Project", a.ProjectID).Title) }, { h: "Client", f: a => esc(S.get("Client", S.get("Project", a.ProjectID).ClientID).ClientName) },
          { h: "Status", f: a => badge(a.Status) }, { h: "Started", f: a => fdate(a.StartDate) }, { h: "Agreed", num: 1, f: a => money(a.AgreedAmount) },
          { h: "Paid", num: 1, f: a => money(a.AmountPaid) }, { h: "Outstanding", num: 1, f: a => money(a.OutstandingAmount) },
          { h: "", f: a => a.Status === "Completed" && !d.Review.some(r => r.AssignmentID === a.AssignmentID && r.ReviewerRole === "Freelancer") ? `<button class="btn sm" data-review="${a.AssignmentID}">Review client</button>` : "" }],
          mine, "No assignments yet. Send proposals to open projects below.")}</div>
      <div class="cols" style="margin-top:16px">
        <div class="card"><div class="card-head"><h2>Open projects for you</h2><span class="muted small">ranked by fn_FreelancerSkillMatch</span></div>
          ${table([{ h: "Project", f: x => `<b>${esc(x.p.Title)}</b><div class="muted small">${esc(catName(x.p.CategoryID))} · due ${fdate(x.p.Deadline)}</div>` },
            { h: "Budget", num: 1, f: x => money(x.p.Budget) }, { h: "Match", num: 1, f: x => `${x.m}%` },
            { h: "", f: x => `<button class="btn sm primary" data-propose="${x.p.ProjectID}">Send proposal</button>` }], open, "No new open projects right now.")}</div>
        <div class="card"><div class="card-head"><h2>My proposals</h2></div>
          ${table([{ h: "Project", f: p => esc(S.get("Project", p.ProjectID).Title) }, { h: "Bid", num: 1, f: p => money(p.BidAmount) }, { h: "Status", f: p => badge(p.Status) }], props, "No proposals yet.")}</div>
      </div>`;
    shell(me, "dashboard", body);
    bindProposal(me); bindReview("Freelancer");
  }

  function clientDashboard(me) {
    const d = S.db, cid = me.ClientID;
    const projects = d.Project.filter(p => p.ClientID === cid);
    const asg = d.Assignment.filter(a => projects.some(p => p.ProjectID === a.ProjectID));
    const pending = d.Payment.filter(p => p.Status === "Pending" && asg.some(a => a.AssignmentID === p.AssignmentID));
    const body = `
      <div class="page-head"><div><h1>${esc(me.profile.Organization)}</h1><p>${esc(me.profile.ClientName)} · ${esc(me.profile.City)}, ${esc(me.profile.Country)}</p></div>
        <button class="btn primary" id="postProject">+ Post a project</button></div>
      <div class="tiles">
        ${tile("Projects", projects.length)}
        ${tile("Open", projects.filter(p => p.Status === "Open").length, "taking proposals")}
        ${tile("In progress", projects.filter(p => p.Status === "In Progress").length)}
        ${tile("Total paid", money(asg.reduce((s, a) => s + a.AmountPaid, 0)), "fn_ClientTotalSpend")}
        ${tile("Pending payments", pending.length, money(pending.reduce((s, p) => s + p.Amount, 0)))}
      </div>
      ${projects.length ? projects.map(p => {
        const pr = d.Proposal.filter(x => x.ProjectID === p.ProjectID), a = asg.find(x => x.ProjectID === p.ProjectID);
        const pays = a ? d.Payment.filter(x => x.AssignmentID === a.AssignmentID) : [];
        return `<div class="card"><div class="card-head"><div><h2>${esc(p.Title)}</h2><div class="muted small">${esc(catName(p.CategoryID))} · posted ${fdate(p.PostedDate)} · due ${fdate(p.Deadline)} · budget ${money(p.Budget)}</div></div>${badge(p.Status)}</div>
          ${a ? `<div class="spread" style="margin-bottom:10px"><div>Assigned to <a href="#/freelancer/${a.FreelancerID}">${esc(S.fullName(S.get("Freelancer", a.FreelancerID)))}</a> · agreed ${money(a.AgreedAmount)} · paid ${money(a.AmountPaid)} · outstanding <b>${money(a.OutstandingAmount)}</b></div>
            <div class="row">${a.Status === "Active" && a.OutstandingAmount > 0 ? `<button class="btn sm" data-pay-new="${a.AssignmentID}">Record payment</button>` : ""}
            ${a.Status === "Completed" && !d.Review.some(r => r.AssignmentID === a.AssignmentID && r.ReviewerRole === "Client") ? `<button class="btn sm primary" data-review="${a.AssignmentID}">Review freelancer</button>` : ""}</div></div>
            ${pays.length ? table([{ h: "Type", f: x => x.PaymentType }, { h: "Method", f: x => x.PaymentMethod }, { h: "Amount", num: 1, f: x => money(x.Amount) }, { h: "Date", f: x => fdate(x.PaymentDate) },
              { h: "Status", f: x => badge(x.Status) }, { h: "", f: x => x.Status === "Pending" ? `<button class="btn sm primary" data-pay="${x.PaymentID}">Pay now</button>` : "" }], pays) : ""}`
          : table([{ h: "Freelancer", f: x => `<a href="#/freelancer/${x.FreelancerID}">${esc(S.fullName(S.get("Freelancer", x.FreelancerID)))}</a> <span class="faint small">${stars(S.get("Freelancer", x.FreelancerID).AvgRating)}</span>` },
              { h: "Message", f: x => `<span class="muted">${esc(x.Message || "")}</span>` }, { h: "Bid", num: 1, f: x => money(x.BidAmount) }, { h: "Days", num: 1, f: x => x.DeliveryDays },
              { h: "Skill match", num: 1, f: x => S.skillMatch(x.FreelancerID, p.ProjectID) + "%" }, { h: "Status", f: x => badge(x.Status) },
              { h: "", f: x => x.Status === "Submitted" && p.Status === "Open" ? `<button class="btn sm primary" data-accept="${x.ProposalID}">Accept</button>` : "" }], pr, "No proposals yet.")}</div>`;
      }).join("") : `<div class="card"><div class="empty">You have not posted a project yet.</div></div>`}`;
    shell(me, "dashboard", body);
    $("#postProject").onclick = () => postProjectModal(me);
    $$("[data-accept]").forEach(b => b.onclick = () => run(() => S.acceptProposal(+b.dataset.accept), "Freelancer selected. The project is now In Progress."));
    $$("[data-pay]").forEach(b => b.onclick = () => run(() => S.payPending(+b.dataset.pay), "Payment recorded"));
    $$("[data-pay-new]").forEach(b => b.onclick = () => paymentModal(+b.dataset.payNew));
    bindReview("Client");
  }
  function postProjectModal(me) {
    const m = modal(`<h2>Post a project</h2><form id="pp">
      <div class="field"><label>Title</label><input class="input" name="Title" required maxlength="150"></div>
      <div class="field"><label>Description</label><textarea class="input" name="Description" required></textarea></div>
      <div class="grid3"><div class="field"><label>Category</label><select class="input" name="CategoryID">${S.db.AI_Category.map(c => opt(c.CategoryID, c.CategoryName)).join("")}</select></div>
        <div class="field"><label>Budget (USD)</label><input class="input" type="number" name="Budget" min="1" step="0.01" required></div>
        <div class="field"><label>Deadline</label><input class="input" type="date" name="Deadline" min="${CFG.TODAY}" required></div></div>
      <label>Required skills</label><div style="margin-bottom:14px">${S.db.AI_Skill.map(s => `<label class="chip" style="cursor:pointer"><input type="checkbox" name="skill" value="${s.SkillID}" style="margin-right:6px">${esc(s.SkillName)}</label>`).join("")}</div>
      <div class="row" style="justify-content:flex-end"><button type="button" class="btn ghost" data-close>Cancel</button><button class="btn primary">Post project</button></div></form>`, { wide: true });
    $("#pp", m.el).onsubmit = async e => {
      e.preventDefault(); const f = formData(e.target); const skills = $$("[name=skill]:checked", m.el).map(c => +c.value);
      if (await run(() => S.postProject({ ClientID: me.ClientID, CategoryID: +f.CategoryID, Title: f.Title, Description: f.Description, Budget: +f.Budget, Deadline: f.Deadline }, skills), "Project posted")) m.close();
    };
  }
  function paymentModal(aid) {
    const a = S.get("Assignment", aid);
    const m = modal(`<h2>Record a payment</h2><p class="muted">Outstanding: <b>${money(a.OutstandingAmount)}</b></p><form id="pm">
      <div class="grid3"><div class="field"><label>Amount</label><input class="input" type="number" name="Amount" min="0.01" step="0.01" max="${a.OutstandingAmount}" value="${a.OutstandingAmount}" required></div>
      <div class="field"><label>Type</label><select class="input" name="PaymentType">${["Milestone", "Final", "Advance"].map(x => opt(x, x)).join("")}</select></div>
      <div class="field"><label>Method</label><select class="input" name="PaymentMethod">${["Bank Transfer", "Card", "PayPal"].map(x => opt(x, x)).join("")}</select></div></div>
      <p class="muted small">A Final payment that clears the balance completes the assignment and the project (trg_Assignment_StatusSync).</p>
      <div class="row" style="justify-content:flex-end"><button type="button" class="btn ghost" data-close>Cancel</button><button class="btn primary">Pay</button></div></form>`);
    $("#pm", m.el).onsubmit = async e => { e.preventDefault(); const f = formData(e.target); if (await run(() => S.recordPayment(aid, +f.Amount, f.PaymentType, f.PaymentMethod), "Payment recorded")) m.close(); };
  }
  function bindProposal(me) {
    $$("[data-propose]").forEach(b => b.onclick = () => {
      const p = S.get("Project", +b.dataset.propose);
      const m = modal(`<h2>Send a proposal</h2><p class="muted">${esc(p.Title)} · budget ${money(p.Budget)}</p><form id="pf">
        <div class="grid2"><div class="field"><label>Your bid (USD)</label><input class="input" type="number" name="BidAmount" min="1" step="0.01" value="${p.Budget}" required></div>
        <div class="field"><label>Delivery days</label><input class="input" type="number" name="DeliveryDays" min="1" value="21" required></div></div>
        <div class="field"><label>Message to the client</label><textarea class="input" name="Message" maxlength="300"></textarea></div>
        <div class="row" style="justify-content:flex-end"><button type="button" class="btn ghost" data-close>Cancel</button><button class="btn primary">Send</button></div></form>`);
      $("#pf", m.el).onsubmit = async e => { e.preventDefault(); const f = formData(e.target);
        if (await run(() => S.submitProposal({ ProjectID: p.ProjectID, FreelancerID: me.FreelancerID, BidAmount: +f.BidAmount, DeliveryDays: +f.DeliveryDays, Message: f.Message || null }), "Proposal sent")) m.close(); };
    });
  }
  function bindReview(role) {
    $$("[data-review]").forEach(b => b.onclick = () => {
      const m = modal(`<h2>Leave a review</h2><form id="rv"><div class="field"><label>Rating</label><select class="input" name="Rating">${[5, 4, 3, 2, 1].map(n => opt(n, "★".repeat(n) + ` (${n})`)).join("")}</select></div>
        <div class="field"><label>Comments</label><textarea class="input" name="Comments" maxlength="500"></textarea></div>
        <div class="row" style="justify-content:flex-end"><button type="button" class="btn ghost" data-close>Cancel</button><button class="btn primary">Submit review</button></div></form>`);
      $("#rv", m.el).onsubmit = async e => { e.preventDefault(); const f = formData(e.target); if (await run(() => S.addReview(+b.dataset.review, role, +f.Rating, f.Comments), "Review saved")) m.close(); };
    });
  }

  /* ============================================================ FIND FREELANCER */
  let findState = { q: "", cat: "", skill: "", country: "", avail: "", maxRate: "", sort: "rating" };
  function find(me) {
    const d = S.db, st = findState;
    const countries = [...new Set(d.Freelancer.map(f => f.Country))].sort();
    const body = `<div class="page-head"><div><h1>Find a freelancer</h1><p>Search ${d.Freelancer.length} AI specialists by skill, category, country, rate and availability.</p></div></div>
      <div class="filters">
        <input class="input" id="fq" placeholder="Search name, headline or skill…" value="${esc(st.q)}">
        <select class="input" id="fcat"><option value="">All categories</option>${d.AI_Category.map(c => opt(c.CategoryID, c.CategoryName, st.cat)).join("")}</select>
        <select class="input" id="fskill"><option value="">Any skill</option>${d.AI_Skill.filter(s => !st.cat || s.CategoryID == st.cat).map(s => opt(s.SkillID, s.SkillName, st.skill)).join("")}</select>
        <select class="input" id="fcountry"><option value="">Any country</option>${countries.map(c => opt(c, c, st.country)).join("")}</select>
        <select class="input" id="favail"><option value="">Any availability</option>${["Available", "Busy", "Unavailable"].map(a => opt(a, a, st.avail)).join("")}</select>
        <select class="input" id="fsort">${[["rating", "Top rated"], ["rateAsc", "Lowest rate"], ["rateDesc", "Highest rate"], ["exp", "Most experienced"], ["new", "Newest"]].map(([v, l]) => opt(v, l, st.sort)).join("")}</select>
      </div>
      <div class="row" style="margin:-4px 0 14px"><label style="margin:0">Max rate: <b id="mrv">${st.maxRate ? "$" + st.maxRate + "/h" : "any"}</b></label>
        <input type="range" id="fmax" min="30" max="80" step="5" value="${st.maxRate || 80}" style="width:220px;accent-color:var(--accent)"><span class="muted small" id="fcount"></span></div>
      <div class="fl-grid" id="flist"></div>`;
    shell(me, "find", body);
    const draw = () => {
      const q = st.q.toLowerCase();
      let list = d.Freelancer.filter(f => {
        const sk = S.skillsOf(f.FreelancerID);
        const skillNames = sk.map(s => S.skill(s.SkillID).SkillName).join(" ").toLowerCase();
        if (q && !(`${f.FirstName} ${f.LastName} ${f.Headline || ""} ${skillNames}`.toLowerCase().includes(q))) return false;
        if (st.cat && !sk.some(s => S.skill(s.SkillID).CategoryID == st.cat) && !d.Portfolio.some(p => p.FreelancerID === f.FreelancerID && p.CategoryID == st.cat)) return false;
        if (st.skill && !sk.some(s => s.SkillID == st.skill)) return false;
        if (st.country && f.Country !== st.country) return false;
        if (st.avail && f.Availability !== st.avail) return false;
        if (st.maxRate && f.HourlyRate > +st.maxRate) return false;
        return true;
      });
      const sorters = { rating: (a, b) => (b.AvgRating || 0) - (a.AvgRating || 0) || b.ExperienceYears - a.ExperienceYears, rateAsc: (a, b) => a.HourlyRate - b.HourlyRate,
        rateDesc: (a, b) => b.HourlyRate - a.HourlyRate, exp: (a, b) => b.ExperienceYears - a.ExperienceYears, new: (a, b) => b.JoinedDate.localeCompare(a.JoinedDate) || b.FreelancerID - a.FreelancerID };
      list.sort(sorters[st.sort]);
      $("#fcount").textContent = `${list.length} freelancer${list.length === 1 ? "" : "s"} found`;
      $("#flist").innerHTML = list.length ? list.map(f => {
        const sk = S.skillsOf(f.FreelancerID).sort((a, b) => S.LEVEL[b.ProficiencyLevel] - S.LEVEL[a.ProficiencyLevel]);
        const pubs = d.Portfolio.filter(p => p.FreelancerID === f.FreelancerID && p.Status === "Published").length;
        return `<a class="fl" href="#/freelancer/${f.FreelancerID}" style="text-decoration:none;color:inherit">
          <div class="fl-top">${avatar(S.fullName(f), f.FreelancerID)}<div><div class="fl-name">${esc(S.fullName(f))}</div><div class="muted small">${esc(f.Country)} · ${f.ExperienceYears} yrs</div></div>
            <div style="margin-left:auto">${badge(f.Availability)}</div></div>
          <div class="muted">${esc(f.Headline || "")}</div>
          <div>${sk.slice(0, 4).map(s => `<span class="chip">${esc(S.skill(s.SkillID).SkillName)}${s.IsVerified ? ' <span style="color:var(--teal)">✓</span>' : ""}</span>`).join("")}</div>
          <div class="fl-meta"><div>${stars(f.AvgRating)}<div class="faint small">${pubs} published work${pubs === 1 ? "" : "s"}</div></div><div class="rate">$${f.HourlyRate}<span class="muted small">/h</span></div></div></a>`;
      }).join("") : `<div class="card empty" style="grid-column:1/-1">No freelancers match these filters.</div>`;
    };
    const bind = (id, key, ev = "change") => $(id).addEventListener(ev, e => { st[key] = e.target.value; if (key === "cat") { st.skill = ""; find(me); return; } draw(); });
    bind("#fq", "q", "input"); bind("#fcat", "cat"); bind("#fskill", "skill"); bind("#fcountry", "country"); bind("#favail", "avail"); bind("#fsort", "sort");
    $("#fmax").oninput = e => { st.maxRate = e.target.value === "80" ? "" : e.target.value; $("#mrv").textContent = st.maxRate ? "$" + st.maxRate + "/h" : "any"; draw(); };
    draw();
  }

  /* ============================================================ PUBLIC PROFILE */
  function portfolioCards(items, canEdit) {
    if (!items.length) return `<div class="empty">No portfolio items yet.</div>`;
    return `<div class="pf-grid">${items.map(p => { const c = COVERS[(p.CategoryID - 1) % COVERS.length];
      return `<div class="pf"><div class="pf-cover" style="--c1:${c[0]};--c2:${c[1]}"><span>${esc(catName(p.CategoryID))}</span></div>
        <div class="pf-body"><div class="spread"><div class="pf-title">${esc(p.Title)}</div>${badge(p.Status)}</div>
          <div class="muted small">${esc(p.Description)}</div>
          ${p.ToolsUsed ? `<div>${p.ToolsUsed.split(",").map(t => `<span class="chip">${esc(t.trim())}</span>`).join("")}</div>` : ""}
          <div class="faint small" style="margin-top:auto">Published ${fdate(p.PublishedDate)}${p.ProjectURL ? ` · <a href="${esc(p.ProjectURL)}" target="_blank" rel="noopener">View project ↗</a>` : ""}</div></div>
        ${canEdit ? `<div class="pf-actions"><button class="btn sm" data-toggle="${p.PortfolioID}">${p.Status === "Published" ? "Unpublish" : "Publish"}</button>
          <button class="btn sm" data-edit="${p.PortfolioID}">Edit</button><button class="btn sm danger" data-del="${p.PortfolioID}">Delete</button></div>` : ""}</div>`; }).join("")}</div>`;
  }
  function bindPortfolioActions() {
    $$("[data-toggle]").forEach(b => b.onclick = () => { const p = S.get("Portfolio", +b.dataset.toggle); run(() => S.updatePortfolio(p.PortfolioID, { Status: p.Status === "Published" ? "Draft" : "Published" }), "Portfolio updated"); });
    $$("[data-del]").forEach(b => b.onclick = async () => { if (await confirmBox("This portfolio item will be removed from your profile.")) run(() => S.deletePortfolio(+b.dataset.del), "Portfolio item deleted"); });
    $$("[data-edit]").forEach(b => b.onclick = () => portfolioForm(S.get("Portfolio", +b.dataset.edit)));
  }
  function freelancerPage(me, id) {
    const f = S.get("Freelancer", id); if (!f) return notFound(me);
    const d = S.db, own = me.FreelancerID === id || me.isAdmin;
    const items = d.Portfolio.filter(p => p.FreelancerID === id && (own || p.Status === "Published"));
    const asg = d.Assignment.filter(a => a.FreelancerID === id);
    const reviews = d.Review.filter(r => r.ReviewerRole === "Client" && asg.some(a => a.AssignmentID === r.AssignmentID));
    const services = d.Freelancer_Service.filter(s => s.FreelancerID === id);
    const body = `<div class="page-head"><a href="#/find" class="muted">← Back to search</a></div>
      <div class="card"><div class="profile-head">${avatar(S.fullName(f), id, "lg")}<div style="flex:1;min-width:220px"><h1 style="margin:0">${esc(S.fullName(f))}</h1>
        <div class="muted">${esc(f.Headline || "")}</div><div class="row" style="margin-top:8px">${badge(f.Availability)} ${stars(f.AvgRating)} <span class="muted small">· ${esc(f.Country)} · joined ${fdate(f.JoinedDate)}</span></div></div>
        <div style="text-align:right"><div class="rate" style="font-size:26px">$${f.HourlyRate}<span class="muted small">/hour</span></div><div class="muted small">${f.ExperienceYears} years experience · ${asg.filter(a => a.Status === "Completed").length} projects completed</div></div></div></div>
      <div class="cols" style="margin-top:16px"><div class="card"><div class="card-head"><h2>Skills</h2></div>
        ${table([{ h: "Skill", f: s => esc(S.skill(s.SkillID).SkillName) }, { h: "Category", f: s => esc(catName(S.skill(s.SkillID).CategoryID)) }, { h: "Level", f: s => s.ProficiencyLevel },
          { h: "Years", num: 1, f: s => s.YearsOfExperience }, { h: "Verified", f: s => s.IsVerified ? '<span class="badge teal">Verified</span>' : '<span class="faint small">No</span>' }], S.skillsOf(id))}</div>
        <div class="card"><div class="card-head"><h2>Services offered</h2></div>
        ${table([{ h: "Service", f: s => esc(S.get("AI_Service", s.ServiceID).ServiceName) }, { h: "Rate", num: 1, f: s => money(s.CustomRate) }, { h: "Days", num: 1, f: s => s.DeliveryDays },
          { h: "", f: s => s.IsAvailable ? '<span class="badge good">Open</span>' : '<span class="badge">Paused</span>' }], services, "No packaged services yet.")}</div></div>
      <div class="card" style="margin-top:16px"><div class="card-head"><h2>Portfolio</h2><span class="muted small">${items.filter(p => p.Status === "Published").length} published</span></div>${portfolioCards(items, own)}</div>
      <div class="card"><div class="card-head"><h2>Client reviews</h2></div>
        ${reviews.length ? reviews.map(r => { const a = S.get("Assignment", r.AssignmentID), p = S.get("Project", a.ProjectID);
          return `<div style="padding:10px 0;border-top:1px solid var(--line-soft)"><div class="spread"><b>${esc(p.Title)}</b>${stars(r.Rating)}</div><div class="muted">"${esc(r.Comments || "")}"</div>
            <div class="faint small">${esc(S.get("Client", p.ClientID).ClientName)} · ${fdate(r.ReviewDate)}</div></div>`; }).join("") : '<div class="empty">No reviews yet.</div>'}</div>`;
    shell(me, "find", body); bindPortfolioActions();
  }

  /* ============================================================ ADD PORTFOLIO */
  let editTarget = null;
  function portfolioForm(item) {
    editTarget = item || null; location.hash = "#/portfolio"; render();
    setTimeout(() => $("#pfForm")?.scrollIntoView({ behavior: "smooth" }), 50);
  }
  function portfolioPage(me) {
    if (me.AccountRole === "Client") {
      return shell(me, "portfolio", `<div class="page-head"><div><h1>Add your portfolio</h1><p>Portfolios belong to freelancers.</p></div></div>
        <div class="card"><div class="empty">You are signed in as a client. Browse finished work on each freelancer's profile in <a href="#/find">Find Freelancer</a>, or sign up separately as a freelancer to publish your own.</div></div>`);
    }
    const d = S.db, e = editTarget;
    const owner = e ? e.FreelancerID : (me.isAdmin ? (portfolioPage.forF || d.Freelancer[0].FreelancerID) : me.FreelancerID);
    const items = d.Portfolio.filter(p => p.FreelancerID === owner).sort((a, b) => b.PublishedDate.localeCompare(a.PublishedDate));
    const body = `<div class="page-head"><div><h1>${e ? "Edit portfolio item" : "Add your portfolio"}</h1><p>Show clients finished AI work. Published items appear on your public profile.</p></div></div>
      <div class="cols"><div class="card" id="pfForm"><form id="pform">
        ${me.isAdmin && !e ? `<div class="field"><label>Freelancer (admin)</label><select class="input" id="pfOwner">${d.Freelancer.map(f => opt(f.FreelancerID, S.fullName(f), owner)).join("")}</select></div>` : ""}
        <div class="field"><label>Project title</label><input class="input" name="Title" required maxlength="150" value="${esc(e?.Title || "")}"></div>
        <div class="field"><label>Description</label><textarea class="input" name="Description" required maxlength="500">${esc(e?.Description || "")}</textarea></div>
        <div class="grid2"><div class="field"><label>AI category</label><select class="input" name="CategoryID">${d.AI_Category.map(c => opt(c.CategoryID, c.CategoryName, e?.CategoryID)).join("")}</select></div>
          <div class="field"><label>Visibility</label><select class="input" name="Status">${["Published", "Draft"].map(s => opt(s, s, e?.Status || "Published")).join("")}</select></div></div>
        <div class="field"><label>Tools used (comma separated)</label><input class="input" name="ToolsUsed" maxlength="200" placeholder="PyTorch, FastAPI, Docker" value="${esc(e?.ToolsUsed || "")}"></div>
        <div class="field"><label>Project link (https://…)</label><input class="input" name="ProjectURL" type="url" pattern="https://.*" maxlength="255" value="${esc(e?.ProjectURL || "")}"></div>
        <div class="row" style="justify-content:flex-end">${e ? '<button type="button" class="btn ghost" id="cancelEdit">Cancel</button>' : ""}<button class="btn primary">${e ? "Save changes" : "Publish to portfolio"}</button></div>
      </form></div>
      <div class="card"><div class="card-head"><h2>Tips for a strong item</h2></div><ul class="muted" style="margin:0;padding-left:18px;line-height:1.9">
        <li>Lead with the result, e.g. "cut stock-outs by 18%".</li><li>Name the dataset size and the model you used.</li><li>Link to a demo, repository or case study.</li><li>Save as Draft until the client approves sharing.</li></ul>
        <div class="tiles" style="margin:16px 0 0;grid-template-columns:1fr 1fr">${tile("Published", items.filter(p => p.Status === "Published").length)}${tile("Drafts", items.filter(p => p.Status === "Draft").length)}</div></div></div>
      <div class="card" style="margin-top:16px"><div class="card-head"><h2>${me.isAdmin ? esc(S.fullName(S.get("Freelancer", owner))) + "'s" : "Your"} portfolio</h2></div>${portfolioCards(items, true)}</div>`;
    shell(me, "portfolio", body); bindPortfolioActions();
    if ($("#pfOwner")) $("#pfOwner").onchange = ev => { portfolioPage.forF = +ev.target.value; render(); };
    if ($("#cancelEdit")) $("#cancelEdit").onclick = () => { editTarget = null; render(); };
    $("#pform").onsubmit = async ev => {
      ev.preventDefault(); const f = formData(ev.target);
      const item = { CategoryID: +f.CategoryID, Title: f.Title.trim(), Description: f.Description.trim(), ToolsUsed: f.ToolsUsed.trim() || null, ProjectURL: f.ProjectURL.trim() || null, Status: f.Status };
      if (e) { if (await run(() => S.updatePortfolio(e.PortfolioID, item), "Portfolio item updated")) { editTarget = null; render(); } }
      else run(() => S.addPortfolio({ FreelancerID: owner, ...item }), item.Status === "Published" ? "Published to your portfolio" : "Saved as draft");
    };
  }

  /* ============================================================ MY PROFILE */
  function profile(me) {
    const d = S.db, acc = `<div class="card"><div class="card-head"><h2>Account</h2></div><dl class="kv">
      <dt>Login email</dt><dd>${esc(me.Email)}</dd><dt>Sign-in method</dt><dd>${me.AuthProvider === "Google" ? GOOGLE_G + " Google" : "Email &amp; password"}</dd>
      <dt>Account type</dt><dd>${me.AccountRole}</dd><dt>Account created</dt><dd>${fdate(me.CreatedDate)}</dd><dt>Last sign-in</dt><dd>${me.LastLoginDate ? esc(me.LastLoginDate.replace("T", " ")) : "—"}</dd></dl></div>`;
    if (me.isAdmin) {
      const a = me.profile, handled = d.Complaint.filter(c => c.HandledByAdminID === a.AdminID);
      return shell(me, "profile", `<div class="page-head"><div><h1>My profile</h1></div></div>
        <div class="card"><div class="profile-head">${avatar(a.FullName, me.AccountID, "lg")}<div><h1 style="margin:0">${esc(a.FullName)}</h1><div class="muted">${esc(a.Role)} · Neural Gig admin team</div>
          <div class="row" style="margin-top:8px"><span class="badge teal">Full access</span><span class="muted small">Joined ${fdate(a.CreatedDate)}</span></div></div></div></div>
        <div class="cols" style="margin-top:16px"><div class="card"><div class="card-head"><h2>Details</h2></div><dl class="kv"><dt>First name</dt><dd>${esc(a.FullName.split(" ")[0])}</dd>
          <dt>Surname</dt><dd>${esc(a.FullName.split(" ").slice(1).join(" "))}</dd><dt>Email</dt><dd>${esc(a.Email)}</dd><dt>Role</dt><dd>${esc(a.Role)}</dd><dt>Admin ID</dt><dd>${a.AdminID}</dd>
          <dt>Complaints handled</dt><dd>${handled.length} (${handled.filter(c => ["Resolved", "Dismissed"].includes(c.Status)).length} closed)</dd></dl></div>
        <div class="card"><div class="card-head"><h2>Permissions</h2></div><ul class="muted" style="margin:0;padding-left:18px;line-height:1.9">
          <li>View, edit and delete rows in all 17 tables</li><li>Manage freelancer and client accounts</li><li>Manage AI categories, skills and services</li>
          <li>Monitor projects, proposals and payments</li><li>Handle complaints and disputes</li><li>Publish portfolio items for any freelancer</li></ul></div></div>${acc}`);
    }
    if (me.AccountRole === "Client") {
      const c = me.profile;
      shell(me, "profile", `<div class="page-head"><div><h1>My profile</h1></div></div>
        <div class="card"><div class="profile-head">${avatar(c.ClientName, me.AccountID, "lg")}<div><h1 style="margin:0">${esc(c.ClientName)}</h1><div class="muted">${esc(c.Organization)} · ${esc(c.City)}, ${esc(c.Country)}</div>
          <div class="muted small" style="margin-top:6px">Client since ${fdate(c.CreatedDate)} · ${d.Project.filter(p => p.ClientID === c.ClientID).length} projects posted</div></div></div></div>
        <div class="card"><div class="card-head"><h2>Edit details</h2></div><form id="cf"><div class="grid2">
          <div class="field"><label>Name</label><input class="input" name="ClientName" required value="${esc(c.ClientName)}"></div>
          <div class="field"><label>Organisation</label><input class="input" name="Organization" required value="${esc(c.Organization)}"></div>
          <div class="field"><label>Contact number</label><input class="input" name="ContactNo" required value="${esc(c.ContactNo)}"></div>
          <div class="field"><label>City</label><input class="input" name="City" required value="${esc(c.City)}"></div>
          <div class="field"><label>Country</label><input class="input" name="Country" required value="${esc(c.Country)}"></div>
          <div class="field"><label>Email</label><input class="input" value="${esc(c.Email)}" readonly></div></div>
          <div class="row" style="justify-content:flex-end"><button class="btn primary">Save</button></div></form></div>${acc}`);
      $("#cf").onsubmit = e => { e.preventDefault(); const f = formData(e.target); Object.keys(f).forEach(k => f[k] = f[k].trim()); run(() => S.updateProfile(f), "Profile saved"); };
      return;
    }
    // freelancer
    const f = me.profile, fid = f.FreelancerID;
    const pubs = d.Portfolio.filter(p => p.FreelancerID === fid && p.Status === "Published").sort((a, b) => b.PublishedDate.localeCompare(a.PublishedDate));
    const asg = d.Assignment.filter(a => a.FreelancerID === fid);
    const have = S.skillsOf(fid).map(s => s.SkillID);
    shell(me, "profile", `<div class="page-head"><div><h1>My profile</h1><p>This is how clients see you. <a href="#/freelancer/${fid}">View public page →</a></p></div></div>
      <div class="card"><div class="profile-head">${avatar(S.fullName(f), fid, "lg")}<div style="flex:1;min-width:220px"><h1 style="margin:0">${esc(S.fullName(f))}</h1><div class="muted">${esc(f.Headline || "Add a headline below")}</div>
        <div class="row" style="margin-top:8px">${badge(f.Availability)} ${stars(f.AvgRating)}</div></div>
        <div class="tiles" style="margin:0;flex:1;min-width:300px;grid-template-columns:repeat(3,1fr)">${tile("Published", pubs.length)}${tile("Completed", asg.filter(a => a.Status === "Completed").length)}${tile("Earned", money(asg.reduce((s, a) => s + a.AmountPaid, 0)))}</div></div></div>
      <div class="cols" style="margin-top:16px"><div class="card"><div class="card-head"><h2>Personal details</h2><span class="muted small">Freelancer #${fid}</span></div><form id="ff"><div class="grid2">
          <div class="field"><label>First name</label><input class="input" name="FirstName" required maxlength="50" value="${esc(f.FirstName)}"></div>
          <div class="field"><label>Surname</label><input class="input" name="LastName" required maxlength="50" value="${esc(f.LastName)}"></div></div>
          <div class="field"><label>Headline</label><input class="input" name="Headline" maxlength="150" value="${esc(f.Headline || "")}"></div>
          <div class="grid3"><div class="field"><label>Country</label><input class="input" name="Country" required value="${esc(f.Country)}"></div>
          <div class="field"><label>Rate (USD/h)</label><input class="input" name="HourlyRate" type="number" min="1" step="0.01" required value="${f.HourlyRate}"></div>
          <div class="field"><label>Experience (yrs)</label><input class="input" name="ExperienceYears" type="number" min="0" required value="${f.ExperienceYears}"></div></div>
          <div class="grid2"><div class="field"><label>Availability</label><select class="input" name="Availability">${["Available", "Busy", "Unavailable"].map(a => opt(a, a, f.Availability)).join("")}</select></div>
          <div class="field"><label>Joined</label><input class="input" value="${fdate(f.JoinedDate)}" readonly></div></div>
          <div class="row" style="justify-content:flex-end"><button class="btn primary">Save details</button></div></form></div>
        <div class="card"><div class="card-head"><h2>Skills</h2></div>
          ${table([{ h: "Skill", f: s => esc(S.skill(s.SkillID).SkillName) }, { h: "Level", f: s => s.ProficiencyLevel }, { h: "Yrs", num: 1, f: s => s.YearsOfExperience },
            { h: "", f: s => (s.IsVerified ? '<span class="badge teal">Verified</span> ' : "") + `<button class="btn sm danger" data-rmskill="${s.SkillID}">Remove</button>` }], S.skillsOf(fid), "Add your first skill below.")}
          <form id="sf" class="row" style="margin-top:12px"><select class="input" name="SkillID" style="flex:2;min-width:160px">${d.AI_Skill.filter(s => !have.includes(s.SkillID)).map(s => opt(s.SkillID, s.SkillName)).join("")}</select>
            <select class="input" name="Level" style="flex:1;min-width:120px">${["Beginner", "Intermediate", "Advanced", "Expert"].map(l => opt(l, l, "Intermediate")).join("")}</select>
            <input class="input" name="Years" type="number" min="0" step="0.5" value="1" style="width:80px"><button class="btn">Add skill</button></form></div></div>
      <div class="card" style="margin-top:16px"><div class="card-head"><h2>Published work</h2><a class="btn sm" href="#/portfolio">+ Add portfolio item</a></div>${portfolioCards(pubs, true)}</div>${acc}`);
    bindPortfolioActions();
    $("#ff").onsubmit = e => { e.preventDefault(); const v = formData(e.target);
      run(() => S.updateProfile({ FirstName: v.FirstName.trim(), LastName: v.LastName.trim(), Headline: v.Headline.trim() || null, Country: v.Country.trim(), HourlyRate: +v.HourlyRate, ExperienceYears: +v.ExperienceYears, Availability: v.Availability }), "Profile saved"); };
    $("#sf").onsubmit = e => { e.preventDefault(); const v = formData(e.target); if (!v.SkillID) return; run(() => S.addSkill(fid, +v.SkillID, v.Level, +v.Years), "Skill added"); };
    $$("[data-rmskill]").forEach(b => b.onclick = () => run(() => S.removeSkill(fid, +b.dataset.rmskill), "Skill removed"));
  }

  /* ============================================================ PROJECTS */
  let projState = { status: "Open", cat: "" };
  function projects(me) {
    const d = S.db, st = projState;
    const list = d.Project.filter(p => (!st.status || p.Status === st.status) && (!st.cat || p.CategoryID == st.cat)).sort((a, b) => b.PostedDate.localeCompare(a.PostedDate));
    const mineSent = me.FreelancerID ? d.Proposal.filter(p => p.FreelancerID === me.FreelancerID).map(p => p.ProjectID) : [];
    const body = `<div class="page-head"><div><h1>Projects</h1><p>AI projects posted by clients on Neural Gig.</p></div>${me.AccountRole === "Client" ? '<button class="btn primary" id="postProject">+ Post a project</button>' : ""}</div>
      <div class="row" style="margin-bottom:14px">${["", "Open", "In Progress", "Completed", "Cancelled"].map(s => `<span class="chip ${st.status === s ? "on" : ""}" data-st="${s}" style="cursor:pointer">${s || "All"} (${d.Project.filter(p => !s || p.Status === s).length})</span>`).join("")}
        <select class="input" id="pcat" style="width:auto;margin-left:auto"><option value="">All categories</option>${d.AI_Category.map(c => opt(c.CategoryID, c.CategoryName, st.cat)).join("")}</select></div>
      ${table([{ h: "Project", f: p => `<b>${esc(p.Title)}</b><div class="muted small">${esc(p.Description)}</div>` },
        { h: "Client", f: p => esc(S.get("Client", p.ClientID).Organization) }, { h: "Category", f: p => esc(catName(p.CategoryID)) },
        { h: "Skills needed", f: p => d.Project_Requirement.filter(r => r.ProjectID === p.ProjectID).map(r => `<span class="chip">${esc(S.skill(r.SkillID).SkillName)}</span>`).join("") },
        { h: "Budget", num: 1, f: p => money(p.Budget) }, { h: "Deadline", f: p => fdate(p.Deadline) }, { h: "Proposals", num: 1, f: p => d.Proposal.filter(x => x.ProjectID === p.ProjectID).length },
        { h: "Status", f: p => badge(p.Status) },
        { h: "", f: p => me.AccountRole === "Freelancer" && p.Status === "Open" ? (mineSent.includes(p.ProjectID) ? '<span class="faint small">Sent</span>' : `<button class="btn sm primary" data-propose="${p.ProjectID}">Propose</button>`) : "" }],
        list, "No projects match.")}`;
    shell(me, "projects", body);
    $$("[data-st]").forEach(c => c.onclick = () => { st.status = c.dataset.st; projects(me); });
    $("#pcat").onchange = e => { st.cat = e.target.value; projects(me); };
    if ($("#postProject")) $("#postProject").onclick = () => postProjectModal(me);
    bindProposal(me);
  }

  /* ============================================================ ADMIN: MANAGE DATABASE */
  let adminState = { table: "Freelancer", q: "" };
  function admin(me) {
    if (!me.isAdmin) return notFound(me);
    const d = S.db, st = adminState, rows = d[st.table];
    const cols = rows.length ? Object.keys(rows[0]) : Object.keys(window.SEED_DB[st.table][0] || {});
    const pk = S.PK[st.table], computed = S.COMPUTED[st.table] || [];
    const q = st.q.toLowerCase();
    const shown = rows.filter(r => !q || cols.some(c => String(r[c] ?? "").toLowerCase().includes(q)));
    const body = `<div class="page-head"><div><h1>Manage database</h1><p>Full admin access to all ${Object.keys(S.PK).length} FreelanceDB tables. Click a cell to edit it; press Enter to save.</p></div></div>
      <div class="row" style="margin-bottom:14px"><select class="input" id="atable" style="width:auto">${Object.keys(S.PK).map(t => opt(t, `${t} (${d[t].length})`, st.table)).join("")}</select>
        <input class="input" id="aq" placeholder="Filter rows…" value="${esc(st.q)}" style="max-width:280px"><span class="muted small">${shown.length} of ${rows.length} rows · PK: ${pk.join(", ")}${computed.length ? ` · computed by triggers: ${computed.join(", ")}` : ""}</span></div>
      <div class="table-wrap" style="max-height:70vh"><table><thead><tr>${cols.map(c => `<th>${esc(c)}</th>`).join("")}<th></th></tr></thead><tbody>
        ${shown.map(r => { const key = JSON.stringify(S.keyOf(st.table, r));
          return `<tr data-key='${esc(key)}'>${cols.map(c => { const v = c === "PasswordHash" && r[c] ? "••••••" + String(r[c]).slice(-6) : r[c];
            const ro = pk.includes(c) || computed.includes(c) || c === "PasswordHash";
            return `<td class="${ro ? "pk" : ""}" ${ro ? "" : `contenteditable="true" data-col="${esc(c)}"`}>${v === null || v === undefined ? '<span class="faint">NULL</span>' : esc(v)}</td>`; }).join("")}
            <td><button class="btn sm danger" data-adel>Delete</button></td></tr>`; }).join("")}</tbody></table></div>`;
    shell(me, "admin", body);
    $("#atable").onchange = e => { st.table = e.target.value; st.q = ""; admin(me); };
    $("#aq").oninput = e => { st.q = e.target.value; clearTimeout(admin.t); admin.t = setTimeout(() => { admin(me); const i = $("#aq"); i.focus(); i.setSelectionRange(i.value.length, i.value.length); }, 250); };
    $$("td[contenteditable]").forEach(td => {
      const orig = td.textContent;
      td.addEventListener("focus", () => { if (td.querySelector(".faint")) td.textContent = ""; });
      td.addEventListener("keydown", e => { if (e.key === "Enter") { e.preventDefault(); td.blur(); } if (e.key === "Escape") { td.textContent = orig; td.blur(); } });
      td.addEventListener("blur", () => {
        const val = td.textContent.trim(); if (val === orig || (val === "" && orig === "NULL")) { admin(me); return; }
        run(() => S.adminUpdate(st.table, JSON.parse(td.parentElement.dataset.key), td.dataset.col, val), `${st.table}.${td.dataset.col} updated`);
      });
    });
    $$("[data-adel]").forEach(b => b.onclick = async () => {
      const key = JSON.parse(b.closest("tr").dataset.key);
      if (await confirmBox(`Delete ${st.table} row ${Object.entries(key).map(([k, v]) => `${k}=${v}`).join(", ")}? Rows that cascade from it are removed too.`)) run(() => S.adminDelete(st.table, key), "Row deleted");
    });
  }

  function notFound(me) { shell(me, "", `<div class="card"><div class="empty">That page does not exist or you do not have access. <a href="#/dashboard">Go to the dashboard</a></div></div>`); }

  /* ============================================================ ROUTER */
  function render() {
    const me = S.db ? S.current() : null;
    if (!me) { if (S.session && S.db) S.logout(); return renderAuth(); }
    const [, page, arg] = (location.hash || "#/dashboard").split("/");
    if (page !== "portfolio") editTarget = null;
    window.scrollTo(0, 0);
    switch (page) {
      case "find": return find(me);
      case "freelancer": return freelancerPage(me, +arg);
      case "portfolio": return portfolioPage(me);
      case "profile": return profile(me);
      case "projects": return projects(me);
      case "admin": return admin(me);
      default: return dashboard(me);
    }
  }
  window.addEventListener("hashchange", render);
  window.addEventListener("DOMContentLoaded", async () => {
    if (CFG.GOOGLE_CLIENT_ID) { const s = document.createElement("script"); s.src = "https://accounts.google.com/gsi/client"; s.async = true; s.onload = () => { if (!S.current()) renderAuth(); }; document.head.appendChild(s); }
    try { await S.init(); } catch (e) { root.innerHTML = `<div class="card" style="margin:40px">Could not load data: ${esc(e.message)}</div>`; return; }
    render();
  });
})();
