/* =====================================================================
   Neural Gig - data layer
   Demo mode : works on a copy of FreelanceDB (js/data.js) stored in the
               browser and re-applies the same rules as the SQL triggers.
   Live mode : forwards every call to the Netlify Function (SQL Server).
   ===================================================================== */
(function () {
  const CFG = window.APP_CONFIG;
  const KEY = "neuralgig.db.v3";
  const SKEY_BASE = "neuralgig.session.v3";

  // primary keys of every table (same as the SQL schema)
  const PK = {
    AI_Category: ["CategoryID"], AI_Skill: ["SkillID"], Freelancer: ["FreelancerID"], Client: ["ClientID"],
    AdminStaff: ["AdminID"], AI_Service: ["ServiceID"], Freelancer_Skill: ["FreelancerID", "SkillID"],
    Freelancer_Service: ["FreelancerID", "ServiceID"], Project: ["ProjectID"], Project_Requirement: ["RequirementID"],
    Proposal: ["ProposalID"], Assignment: ["AssignmentID"], Payment: ["PaymentID"], Review: ["ReviewID"],
    Complaint: ["ComplaintID"], Portfolio: ["PortfolioID"], UserAccount: ["AccountID"]
  };
  // foreign keys: [child, childCol, parent, parentCol, onDelete]
  const FK = [
    ["AI_Skill", "CategoryID", "AI_Category", "CategoryID", "restrict"],
    ["AI_Service", "CategoryID", "AI_Category", "CategoryID", "restrict"],
    ["Freelancer_Skill", "FreelancerID", "Freelancer", "FreelancerID", "cascade"],
    ["Freelancer_Skill", "SkillID", "AI_Skill", "SkillID", "restrict"],
    ["Freelancer_Service", "FreelancerID", "Freelancer", "FreelancerID", "cascade"],
    ["Freelancer_Service", "ServiceID", "AI_Service", "ServiceID", "restrict"],
    ["Project", "ClientID", "Client", "ClientID", "restrict"],
    ["Project", "CategoryID", "AI_Category", "CategoryID", "restrict"],
    ["Project_Requirement", "ProjectID", "Project", "ProjectID", "cascade"],
    ["Project_Requirement", "SkillID", "AI_Skill", "SkillID", "restrict"],
    ["Proposal", "ProjectID", "Project", "ProjectID", "restrict"],
    ["Proposal", "FreelancerID", "Freelancer", "FreelancerID", "restrict"],
    ["Assignment", "ProjectID", "Project", "ProjectID", "restrict"],
    ["Assignment", "FreelancerID", "Freelancer", "FreelancerID", "restrict"],
    ["Assignment", "ProposalID", "Proposal", "ProposalID", "restrict"],
    ["Payment", "AssignmentID", "Assignment", "AssignmentID", "restrict"],
    ["Review", "AssignmentID", "Assignment", "AssignmentID", "restrict"],
    ["Complaint", "ProjectID", "Project", "ProjectID", "restrict"],
    ["Complaint", "ClientID", "Client", "ClientID", "restrict"],
    ["Complaint", "FreelancerID", "Freelancer", "FreelancerID", "restrict"],
    ["Complaint", "HandledByAdminID", "AdminStaff", "AdminID", "restrict"],
    ["Portfolio", "FreelancerID", "Freelancer", "FreelancerID", "cascade"],
    ["Portfolio", "CategoryID", "AI_Category", "CategoryID", "restrict"],
    ["UserAccount", "FreelancerID", "Freelancer", "FreelancerID", "cascade"],
    ["UserAccount", "ClientID", "Client", "ClientID", "cascade"],
    ["UserAccount", "AdminID", "AdminStaff", "AdminID", "cascade"]
  ];
  const COMPUTED = { Assignment: ["OutstandingAmount", "AmountPaid"], Freelancer: ["AvgRating"] };
  const LEVEL = { Beginner: 1, Intermediate: 2, Advanced: 3, Expert: 4 };

  const clone = o => JSON.parse(JSON.stringify(o));
  const today = () => CFG.TODAY;
  async function sha256(s) {
    const b = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(s));
    return [...new Uint8Array(b)].map(x => x.toString(16).padStart(2, "0")).join("");
  }
  function fail(msg) { const e = new Error(msg); e.userMessage = msg; throw e; }

  const S = {
    db: null, session: null, PK, FK, LEVEL, COMPUTED,
    offline: false,                                   // true when USE_API is on but the API can't be reached
    get live() { return !!CFG.USE_API && !this.offline; },
    get skey() { return SKEY_BASE + (this.live ? ".live" : ".demo"); },

    /* ------------------------------------------------ boot / persistence */
    async init() {
      if (CFG.USE_API) {                               // live mode: check the API first, fall back to demo data
        try { await this.api("GET", "health", null, 6000); } catch { this.offline = true; }
      }
      try { this.session = JSON.parse(localStorage.getItem(this.skey) || "null"); } catch { this.session = null; }
      if (this.live) {
        if (this.session) { try { await this.reload(); } catch { this.logout(); } }
        return;
      }
      let saved = null;
      try { saved = JSON.parse(localStorage.getItem(KEY) || "null"); } catch {}
      this.db = saved || clone(window.SEED_DB);
      this.recompute();
    },
    save() { if (!this.live) { try { localStorage.setItem(KEY, JSON.stringify(this.db)); } catch {} } },
    resetDemo() { localStorage.removeItem(KEY); this.db = clone(window.SEED_DB); this.recompute(); this.save(); },
    async reload() { this.db = await this.api("GET", "snapshot"); },

    async api(method, path, body, timeoutMs = 15000) {
      const ctl = new AbortController(), timer = setTimeout(() => ctl.abort(), timeoutMs);
      let r;
      try {
        r = await fetch(`${CFG.API_BASE.replace(/\/$/, "")}/${path}`, {
          method, signal: ctl.signal,
          headers: { "Content-Type": "application/json",
                     "ngrok-skip-browser-warning": "true",      // skips ngrok's free-plan warning page
                     ...(this.session?.token ? { Authorization: "Bearer " + this.session.token } : {}) },
          body: body ? JSON.stringify(body) : undefined
        });
      } catch { fail("Can't reach the live database. Check that the API server and ngrok are running."); }
      finally { clearTimeout(timer); }
      const data = await r.json().catch(() => ({}));
      if (!r.ok) fail(data.error || `Server error (${r.status})`);
      return data;
    },
    // in live mode: call the API, then refresh the snapshot
    async liveWrite(method, path, body) { const res = await this.api(method, path, body); await this.reload(); return res; },

    /* ------------------------------------------------ helpers */
    t(name) { return this.db[name]; },
    get(table, id) { const k = PK[table][0]; return this.db[table].find(r => r[k] === id); },
    nextId(table) { const k = PK[table][0]; return this.db[table].reduce((m, r) => Math.max(m, r[k]), 0) + 1; },
    category(id) { return this.get("AI_Category", id); },
    skill(id) { return this.get("AI_Skill", id); },
    fullName(f) { return f ? `${f.FirstName} ${f.LastName}` : "—"; },
    skillsOf(fid) { return this.db.Freelancer_Skill.filter(s => s.FreelancerID === fid); },
    platformFee(a) { return a > 0 ? Math.max(5, Math.round(a * 10) / 100) : 0; },   // fn_PlatformFee
    skillMatch(fid, pid) {                                                           // fn_FreelancerSkillMatch
      const req = this.db.Project_Requirement.filter(r => r.ProjectID === pid);
      if (!req.length) return 100;
      const met = req.filter(r => this.db.Freelancer_Skill.some(s => s.FreelancerID === fid && s.SkillID === r.SkillID &&
        LEVEL[s.ProficiencyLevel] >= LEVEL[r.MinProficiency] && s.YearsOfExperience >= r.MinExperience)).length;
      return Math.round(met * 10000 / req.length) / 100;
    },

    /* ------------------------------------------------ trigger emulation */
    recompute() {
      const d = this.db;
      d.Assignment.forEach(a => {                                       // trg_Payment_UpdateAssignment
        a.AmountPaid = d.Payment.filter(p => p.AssignmentID === a.AssignmentID && p.Status === "Paid").reduce((s, p) => s + p.Amount, 0);
        a.OutstandingAmount = a.AgreedAmount - a.AmountPaid;
      });
      d.Freelancer.forEach(f => {                                       // trg_Review_UpdateFreelancerRating
        const r = d.Review.filter(v => v.ReviewerRole === "Client" && d.Assignment.find(a => a.AssignmentID === v.AssignmentID)?.FreelancerID === f.FreelancerID);
        f.AvgRating = r.length ? Math.round(r.reduce((s, v) => s + v.Rating, 0) * 100 / r.length) / 100 : null;
      });
    },

    /* ------------------------------------------------ authentication */
    current() {
      if (!this.session || !this.db) return null;
      const acc = this.db.UserAccount.find(a => a.AccountID === this.session.accountId);
      if (!acc) return null;
      const profile = acc.AccountRole === "Freelancer" ? this.get("Freelancer", acc.FreelancerID)
        : acc.AccountRole === "Client" ? this.get("Client", acc.ClientID) : this.get("AdminStaff", acc.AdminID);
      const name = acc.AccountRole === "Freelancer" ? this.fullName(profile) : acc.AccountRole === "Client" ? profile.ClientName : profile.FullName;
      return { ...acc, profile, name, isAdmin: acc.AccountRole === "Admin" };
    },
    startSession(acc, token) {
      this.session = { accountId: acc.AccountID, token };
      localStorage.setItem(this.skey, JSON.stringify(this.session));
    },
    logout() { this.session = null; localStorage.removeItem(this.skey); if (this.live) this.db = null; },

    async login(email, password) {
      email = email.trim().toLowerCase();
      if (this.live) {
        const r = await this.api("POST", "login", { email, password });
        this.session = { accountId: r.accountId, token: r.token }; localStorage.setItem(this.skey, JSON.stringify(this.session));
        await this.reload(); return;
      }
      const acc = this.db.UserAccount.find(a => a.Email.toLowerCase() === email);
      if (!acc) fail("No account uses that email.");
      if (acc.AuthProvider === "Google") fail("This account signs in with Google. Use the Google button.");
      if (!acc.IsActive) fail("This account is disabled. Contact an administrator.");
      if (acc.PasswordHash !== await sha256(password)) fail("Wrong password.");
      acc.LastLoginDate = new Date().toISOString().slice(0, 19); this.save(); this.startSession(acc);
    },
    // google: {email, given_name, family_name, credential?}. Returns {needsSignup, google} for new people.
    async loginGoogle(g) {
      if (this.live) {
        const r = await this.api("POST", "login-google", { credential: g.credential, email: g.email, given_name: g.given_name, family_name: g.family_name });
        if (r.needsSignup) return r;
        this.session = { accountId: r.accountId, token: r.token }; localStorage.setItem(this.skey, JSON.stringify(this.session));
        await this.reload(); return {};
      }
      const acc = this.db.UserAccount.find(a => a.Email.toLowerCase() === g.email.toLowerCase());
      if (!acc) return { needsSignup: true, google: g };
      if (!acc.IsActive) fail("This account is disabled. Contact an administrator.");
      acc.LastLoginDate = new Date().toISOString().slice(0, 19); this.save(); this.startSession(acc); return {};
    },
    // role: 'Freelancer' | 'Client'. data holds the profile fields. provider 'Google' | 'Email'
    async register(role, data, provider, password, credential) {
      if (this.live) {
        const r = await this.api("POST", "register", { role, data, provider, password, credential });
        this.session = { accountId: r.accountId, token: r.token }; localStorage.setItem(this.skey, JSON.stringify(this.session));
        await this.reload(); return;
      }
      const email = data.Email.trim().toLowerCase();
      if (!/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email)) fail("Enter a valid email address.");
      if (this.db.UserAccount.some(a => a.Email.toLowerCase() === email)) fail("An account with this email already exists.");
      if (provider === "Email" && (!password || password.length < 8)) fail("Password must be at least 8 characters.");
      const acc = { AccountID: this.nextId("UserAccount"), Email: email, AccountRole: role, AuthProvider: provider,
        PasswordHash: provider === "Email" ? await sha256(password) : null, FreelancerID: null, ClientID: null, AdminID: null,
        IsActive: 1, CreatedDate: today(), LastLoginDate: new Date().toISOString().slice(0, 19) };
      if (role === "Freelancer") {                                       // sp_RegisterFreelancerAccount
        if (!(data.HourlyRate > 0)) fail("Hourly rate must be greater than 0.");
        const f = { FreelancerID: this.nextId("Freelancer"), FirstName: data.FirstName.trim(), LastName: data.LastName.trim(), Email: email,
          Headline: data.Headline || null, Country: data.Country.trim(), HourlyRate: +data.HourlyRate, ExperienceYears: +data.ExperienceYears || 0,
          Availability: "Available", JoinedDate: today(), AvgRating: null };
        this.db.Freelancer.push(f); acc.FreelancerID = f.FreelancerID;
      } else {
        const c = { ClientID: this.nextId("Client"), ClientName: data.ClientName.trim(), Email: email, Organization: data.Organization.trim(),
          ContactNo: data.ContactNo.trim(), City: data.City.trim(), Country: data.Country.trim(), CreatedDate: today() };
        this.db.Client.push(c); acc.ClientID = c.ClientID;
      }
      this.db.UserAccount.push(acc); this.save(); this.startSession(acc);
    },

    /* ------------------------------------------------ profile */
    async updateProfile(changes) {
      const me = this.current();
      if (this.live) return this.liveWrite("PATCH", "profile", changes);
      if (changes.HourlyRate !== undefined && !(+changes.HourlyRate > 0)) fail("Hourly rate must be greater than 0.");
      Object.assign(me.profile, changes); this.save();
    },
    async addSkill(fid, SkillID, ProficiencyLevel, YearsOfExperience) {
      if (this.live) return this.liveWrite("POST", "skill", { FreelancerID: fid, SkillID, ProficiencyLevel, YearsOfExperience });
      if (this.db.Freelancer_Skill.some(s => s.FreelancerID === fid && s.SkillID === SkillID)) fail("You already listed this skill.");
      this.db.Freelancer_Skill.push({ FreelancerID: fid, SkillID, ProficiencyLevel, YearsOfExperience: +YearsOfExperience, IsVerified: 0 }); this.save();
    },
    async removeSkill(fid, SkillID) {
      if (this.live) return this.liveWrite("DELETE", `skill?f=${fid}&s=${SkillID}`);
      this.db.Freelancer_Skill = this.db.Freelancer_Skill.filter(s => !(s.FreelancerID === fid && s.SkillID === SkillID)); this.save();
    },

    /* ------------------------------------------------ portfolio (sp_AddPortfolioItem) */
    async addPortfolio(item) {
      if (item.ProjectURL && !/^https:\/\//.test(item.ProjectURL)) fail("Project link must start with https://");
      if (this.live) return this.liveWrite("POST", "portfolio", item);
      this.db.Portfolio.push({ PortfolioID: this.nextId("Portfolio"), PublishedDate: today(), ...item }); this.save();
    },
    async updatePortfolio(id, changes) {
      if (this.live) return this.liveWrite("PATCH", `portfolio?id=${id}`, changes);
      Object.assign(this.get("Portfolio", id), changes); this.save();
    },
    async deletePortfolio(id) {
      if (this.live) return this.liveWrite("DELETE", `portfolio?id=${id}`);
      this.db.Portfolio = this.db.Portfolio.filter(p => p.PortfolioID !== id); this.save();
    },

    /* ------------------------------------------------ projects & proposals */
    async postProject(p, skillIds) {                                     // sp_RegisterProject
      if (this.live) return this.liveWrite("POST", "project", { ...p, SkillIDs: skillIds.join(",") });
      if (!(p.Budget > 0)) fail("Budget must be greater than 0.");
      if (p.Deadline < today()) fail("Deadline cannot be in the past.");
      const id = this.nextId("Project");
      this.db.Project.push({ ProjectID: id, ...p, PostedDate: today(), Status: "Open" });
      skillIds.forEach(s => this.db.Project_Requirement.push({ RequirementID: this.nextId("Project_Requirement"), ProjectID: id, SkillID: s,
        Description: null, MinProficiency: "Intermediate", MinExperience: 1, IsMandatory: 1 }));
      this.save();
    },
    async submitProposal(pr) {                                           // trg_Proposal_Validate
      if (this.live) return this.liveWrite("POST", "proposal", pr);
      const p = this.get("Project", pr.ProjectID);
      if (p.Status !== "Open") fail("Proposals can only be sent to Open projects.");
      if (this.db.Proposal.some(x => x.ProjectID === pr.ProjectID && x.FreelancerID === pr.FreelancerID)) fail("You already sent a proposal for this project.");
      if (!(pr.BidAmount > 0) || !(pr.DeliveryDays > 0)) fail("Bid and delivery days must be greater than 0.");
      this.db.Proposal.push({ ProposalID: this.nextId("Proposal"), ...pr, Status: "Submitted", SubmittedDate: today() }); this.save();
    },
    async acceptProposal(pid) {                                          // sp_AcceptProposal + trg_Assignment_AfterInsert
      if (this.live) return this.liveWrite("POST", "accept-proposal", { ProposalID: pid });
      const pr = this.get("Proposal", pid), p = this.get("Project", pr.ProjectID);
      if (pr.Status !== "Submitted" || p.Status !== "Open") fail("Proposal is not Submitted or the project is no longer Open.");
      this.db.Assignment.push({ AssignmentID: this.nextId("Assignment"), ProjectID: p.ProjectID, FreelancerID: pr.FreelancerID, ProposalID: pid,
        AgreedAmount: pr.BidAmount, AmountPaid: 0, OutstandingAmount: pr.BidAmount, StartDate: today(), EndDate: null, Status: "Active" });
      p.Status = "In Progress"; pr.Status = "Accepted";
      this.db.Proposal.forEach(x => { if (x.ProjectID === p.ProjectID && x.ProposalID !== pid && x.Status === "Submitted") x.Status = "Rejected"; });
      this.get("Freelancer", pr.FreelancerID).Availability = "Busy";
      this.save();
    },
    async recordPayment(aid, amount, type, method) {                     // sp_RecordPayment + triggers
      if (this.live) return this.liveWrite("POST", "payment", { AssignmentID: aid, Amount: amount, PaymentType: type, PaymentMethod: method });
      const a = this.get("Assignment", aid);
      if (!a || a.Status !== "Active") fail("Assignment not found or not Active.");
      if (!(amount > 0) || amount > a.OutstandingAmount) fail("Payment must be more than 0 and not larger than the outstanding amount.");
      this.db.Payment.push({ PaymentID: this.nextId("Payment"), AssignmentID: aid, Amount: amount, PaymentType: type, PaymentMethod: method, Status: "Paid",
        PaymentDate: today() < a.StartDate ? a.StartDate : today() });
      this.recompute();
      if (type === "Final" && a.OutstandingAmount === 0) this._closeAssignment(a, "Completed");
      this.save();
    },
    async payPending(paymentId) {
      if (this.live) return this.liveWrite("POST", "pay-pending", { PaymentID: paymentId });
      const p = this.get("Payment", paymentId), a = this.get("Assignment", p.AssignmentID);
      if (p.Status !== "Pending") fail("Only pending payments can be paid.");
      if (p.Amount > a.OutstandingAmount) fail("Payment is larger than the outstanding amount.");
      p.Status = "Paid"; p.PaymentDate = today() < a.StartDate ? a.StartDate : today(); this.recompute();
      if (p.PaymentType === "Final" && a.OutstandingAmount === 0 && a.Status === "Active") this._closeAssignment(a, "Completed");
      this.save();
    },
    _closeAssignment(a, status) {                                        // trg_Assignment_StatusSync
      a.Status = status; a.EndDate = a.EndDate || (today() < a.StartDate ? a.StartDate : today());
      this.get("Project", a.ProjectID).Status = status;
      const f = this.get("Freelancer", a.FreelancerID);
      if (f.Availability === "Busy" && !this.db.Assignment.some(x => x.FreelancerID === f.FreelancerID && x.Status === "Active")) f.Availability = "Available";
    },
    async addReview(aid, role, rating, comments) {                       // trg_Review_UpdateFreelancerRating
      if (this.live) return this.liveWrite("POST", "review", { AssignmentID: aid, ReviewerRole: role, Rating: rating, Comments: comments });
      const a = this.get("Assignment", aid);
      if (a.Status !== "Completed") fail("Reviews can only be added to completed assignments.");
      if (this.db.Review.some(r => r.AssignmentID === aid && r.ReviewerRole === role)) fail("You already reviewed this assignment.");
      this.db.Review.push({ ReviewID: this.nextId("Review"), AssignmentID: aid, ReviewerRole: role, Rating: rating, Comments: comments || null,
        ReviewDate: today() < a.EndDate ? a.EndDate : today() });
      this.recompute(); this.save();
    },

    /* ------------------------------------------------ admin */
    async updateComplaint(id, status, adminId) {
      if (this.live) return this.liveWrite("PATCH", `complaint?id=${id}`, { Status: status });
      const c = this.get("Complaint", id);
      c.Status = status; c.HandledByAdminID = c.HandledByAdminID || adminId;
      c.ResolvedDate = ["Resolved", "Dismissed"].includes(status) ? (c.ResolvedDate || (today() < c.CreatedDate ? c.CreatedDate : today())) : null;
      this.save();
    },
    keyOf(table, row) { return Object.fromEntries(PK[table].map(k => [k, row[k]])); },
    match(row, key) { return Object.keys(key).every(k => row[k] === key[k]); },
    async adminUpdate(table, key, col, raw) {
      if (this.live) return this.liveWrite("POST", "admin/update", { table, key, col, value: raw });
      const row = this.db[table].find(r => this.match(r, key));
      const old = row[col];
      let v = raw === "" || raw === "NULL" ? null : raw;
      if (v !== null && typeof old === "number") { v = Number(v); if (Number.isNaN(v)) fail(`${col} must be a number.`); }
      row[col] = v; this.recompute(); this.save();
    },
    async adminDelete(table, key) {
      if (this.live) return this.liveWrite("POST", "admin/delete", { table, key });
      const del = (t, k) => {
        const row = this.db[t].find(r => this.match(r, k)); if (!row) return;
        for (const [child, cc, parent, pc, mode] of FK) {
          if (parent !== t) continue;
          const kids = this.db[child].filter(r => r[cc] === row[pc]);
          if (!kids.length) continue;
          if (mode === "restrict") fail(`Cannot delete: ${kids.length} row(s) in ${child} still reference it (FOREIGN KEY).`);
          kids.forEach(kid => del(child, this.keyOf(child, kid)));
        }
        this.db[t] = this.db[t].filter(r => !this.match(r, k));
      };
      const snapshot = clone(this.db);
      try { del(table, key); } catch (e) { this.db = snapshot; throw e; }
      this.recompute(); this.save();
    }
  };
  window.Store = S;
})();
