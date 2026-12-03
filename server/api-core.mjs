/* =====================================================================
   Neural Gig - API routes (shared by server.mjs and the Netlify Function)
   Only used when USE_API = true in js/config.js.

   Environment variables (Netlify > Site configuration > Environment):
     DB_SERVER         public host name / IP of SQL Server (e.g. myhome.ddns.net)
     DB_PORT           1433
     DB_NAME           FreelanceDB
     DB_USER           neuralgig_app       (SQL login, not "sa")
     DB_PASSWORD       ********
     DB_ENCRYPT        true | false        (false for a local Express without a cert)
     SESSION_SECRET    long random string used to sign login tokens
     GOOGLE_CLIENT_ID  same value as in js/config.js
     ALLOW_DEMO_GOOGLE true = the demo Google account chooser works without a
                       Google client ID (fine for coursework, never for a real site)
   ===================================================================== */
import sql from "mssql";
import crypto from "node:crypto";

const PK = {
  AI_Category: ["CategoryID"], AI_Skill: ["SkillID"], Freelancer: ["FreelancerID"], Client: ["ClientID"],
  AdminStaff: ["AdminID"], AI_Service: ["ServiceID"], Freelancer_Skill: ["FreelancerID", "SkillID"],
  Freelancer_Service: ["FreelancerID", "ServiceID"], Project: ["ProjectID"], Project_Requirement: ["RequirementID"],
  Proposal: ["ProposalID"], Assignment: ["AssignmentID"], Payment: ["PaymentID"], Review: ["ReviewID"],
  Complaint: ["ComplaintID"], Portfolio: ["PortfolioID"], UserAccount: ["AccountID"]
};
const READ_ONLY = { Assignment: ["AmountPaid", "OutstandingAmount"], Freelancer: ["AvgRating"], UserAccount: ["PasswordHash"] };

let poolPromise;
function pool() {
  if (!poolPromise) {
    poolPromise = new sql.ConnectionPool({
      server: process.env.DB_SERVER, ...(process.env.DB_INSTANCE ? {} : { port: +(process.env.DB_PORT || 1433) }), database: process.env.DB_NAME || "FreelanceDB",
      user: process.env.DB_USER, password: process.env.DB_PASSWORD,
      options: { encrypt: process.env.DB_ENCRYPT === "true", trustServerCertificate: true,
                 ...(process.env.DB_INSTANCE ? { instanceName: process.env.DB_INSTANCE } : {}) },
      pool: { max: 4, idleTimeoutMillis: 20000 }
    }).connect().catch(e => { poolPromise = null; throw e; });
  }
  return poolPromise;
}
async function q(text, params = {}) {
  const r = (await pool()).request();
  for (const [k, v] of Object.entries(params)) r.input(k, v);
  return r.query(text);
}

/* ---------------- tokens (HMAC signed, 12 h) ---------------- */
const b64 = s => Buffer.from(s).toString("base64url");
function sign(payload) {
  const body = b64(JSON.stringify({ ...payload, exp: Date.now() + 12 * 3600e3 }));
  return body + "." + crypto.createHmac("sha256", process.env.SESSION_SECRET).update(body).digest("base64url");
}
function verify(token) {
  if (!token) return null;
  const [body, sig] = token.split(".");
  const good = crypto.createHmac("sha256", process.env.SESSION_SECRET).update(body || "").digest("base64url");
  if (!sig || sig.length !== good.length || !crypto.timingSafeEqual(Buffer.from(sig), Buffer.from(good))) return null;
  const p = JSON.parse(Buffer.from(body, "base64url").toString());
  return p.exp > Date.now() ? p : null;
}
const tokenFor = a => sign({ aid: a.AccountID, role: a.AccountRole, fid: a.FreelancerID, cid: a.ClientID, adm: a.AdminID });

/* ---------------- helpers ---------------- */
const json = (status, data) => new Response(JSON.stringify(data), { status, headers: { "Content-Type": "application/json" } });
class HttpError extends Error { constructor(s, m) { super(m); this.status = s; } }
const need = (cond, status, msg) => { if (!cond) throw new HttpError(status, msg); };
const ident = s => { need(/^[A-Za-z_][A-Za-z0-9_]*$/.test(s), 400, "Bad identifier"); return `[${s}]`; };
function clean(v) {
  if (v instanceof Date) return v.toISOString().slice(0, v.getUTCHours() || v.getUTCMinutes() || v.getUTCSeconds() ? 19 : 10);
  if (typeof v === "boolean") return v ? 1 : 0;
  return v;
}
async function columns(table) {
  const r = await q("SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = @t", { t: table });
  return r.recordset.map(x => x.COLUMN_NAME);
}
function whereKey(table, key, params) {
  return PK[table].map((k, i) => { params["k" + i] = key[k]; need(key[k] !== undefined, 400, "Missing key"); return `${ident(k)} = @k${i}`; }).join(" AND ");
}
async function googleProfile(credential, demo = {}) {
  // ALLOW_DEMO_GOOGLE=true lets the built-in account chooser work without a Google client ID (coursework demos only)
  if (!credential && process.env.ALLOW_DEMO_GOOGLE === "true") {
    need(demo.email, 400, "Missing email");
    return { email: demo.email, given_name: demo.given_name || "", family_name: demo.family_name || "" };
  }
  need(credential, 400, "Missing Google credential");
  const r = await fetch("https://oauth2.googleapis.com/tokeninfo?id_token=" + encodeURIComponent(credential));
  const g = await r.json();
  need(r.ok && g.aud === process.env.GOOGLE_CLIENT_ID && g.email_verified === "true", 401, "Google sign-in could not be verified");
  return g;
}
async function ownsPortfolio(user, id) {
  if (user.role === "Admin") return true;
  const r = await q("SELECT FreelancerID FROM Portfolio WHERE PortfolioID = @id", { id });
  return r.recordset[0]?.FreelancerID === user.fid;
}

/* ---------------- routes ---------------- */
const routes = {
  async "GET health"() {
    const r = await q("SELECT DB_NAME() AS db, CONVERT(varchar(10), GETDATE(), 23) AS today");
    return { ok: true, ...r.recordset[0] };
  },
  async "GET snapshot"({ user }) {
    need(user, 401, "Sign in first");
    const out = {};
    for (const t of Object.keys(PK)) {
      const r = await q(`SELECT * FROM ${ident(t)}`);
      out[t] = r.recordset.map(row => Object.fromEntries(Object.entries(row).map(([k, v]) => [k, k === "PasswordHash" ? (v ? "set" : null) : clean(v)])));
    }
    return out;
  },
  async "POST login"({ body }) {
    const r = await q(`SELECT * FROM UserAccount WHERE Email = @e AND AuthProvider = 'Email' AND IsActive = 1
                       AND PasswordHash = HASHBYTES('SHA2_256', CAST(@p AS VARCHAR(100)))`, { e: body.email, p: body.password });
    const a = r.recordset[0]; need(a, 401, "Wrong email or password.");
    await q("UPDATE UserAccount SET LastLoginDate = SYSDATETIME() WHERE AccountID = @id", { id: a.AccountID });
    return { accountId: a.AccountID, token: tokenFor(a) };
  },
  async "GET demo-accounts"() {
    need(process.env.ALLOW_DEMO_GOOGLE === "true", 404, "Not found");
    const r = await q(`SELECT ua.AccountID, ua.Email, ua.AccountRole, COALESCE(f.FirstName + ' ' + f.LastName, c.ClientName) AS Name
                       FROM UserAccount ua LEFT JOIN Freelancer f ON f.FreelancerID = ua.FreelancerID LEFT JOIN Client c ON c.ClientID = ua.ClientID
                       WHERE ua.AuthProvider = 'Google' AND ua.IsActive = 1 ORDER BY ua.AccountID`);
    return r.recordset;
  },
  async "POST login-google"({ body }) {
    const g = await googleProfile(body.credential, body);
    const r = await q("SELECT * FROM UserAccount WHERE Email = @e AND IsActive = 1", { e: g.email });
    const a = r.recordset[0];
    if (!a) return { needsSignup: true, google: { email: g.email, given_name: g.given_name || "", family_name: g.family_name || "", credential: body.credential } };
    await q("UPDATE UserAccount SET LastLoginDate = SYSDATETIME() WHERE AccountID = @id", { id: a.AccountID });
    return { accountId: a.AccountID, token: tokenFor(a) };
  },
  async "POST register"({ body }) {
    const { role, data, provider, password } = body;
    let email = data.Email;
    if (provider === "Google") email = (await googleProfile(body.credential, { email: data.Email })).email;
    else need(password && password.length >= 8, 400, "Password must be at least 8 characters.");
    if (role === "Freelancer") {
      const r = (await pool()).request();
      r.input("FirstName", data.FirstName).input("LastName", data.LastName).input("Email", email).input("Country", data.Country)
       .input("HourlyRate", sql.Decimal(10, 2), +data.HourlyRate).input("Experience", +data.ExperienceYears || 0).input("Headline", data.Headline || null)
       .input("AuthProvider", provider).input("Password", sql.VarChar(100), provider === "Email" ? password : null).output("NewFreelancerID", sql.Int);
      await r.execute("sp_RegisterFreelancerAccount");
    } else {
      await q(`BEGIN TRAN;
        INSERT INTO Client (ClientName, Email, Organization, ContactNo, City, Country) VALUES (@n, @e, @o, @c, @city, @ctry);
        INSERT INTO UserAccount (Email, AccountRole, AuthProvider, PasswordHash, ClientID)
        VALUES (@e, 'Client', @prov, CASE WHEN @p IS NULL THEN NULL ELSE HASHBYTES('SHA2_256', CAST(@p AS VARCHAR(100))) END, SCOPE_IDENTITY());
        COMMIT;`, { n: data.ClientName, e: email, o: data.Organization, c: data.ContactNo, city: data.City, ctry: data.Country, prov: provider, p: provider === "Email" ? password : null });
    }
    const a = (await q("SELECT * FROM UserAccount WHERE Email = @e", { e: email })).recordset[0];
    return { accountId: a.AccountID, token: tokenFor(a) };
  },
  async "PATCH profile"({ user, body }) {
    need(user, 401, "Sign in first");
    const allowed = user.role === "Freelancer" ? ["FirstName", "LastName", "Headline", "Country", "HourlyRate", "ExperienceYears", "Availability"]
      : user.role === "Client" ? ["ClientName", "Organization", "ContactNo", "City", "Country"] : [];
    const table = user.role === "Freelancer" ? "Freelancer" : "Client", id = user.role === "Freelancer" ? user.fid : user.cid;
    const sets = [], params = { id };
    Object.entries(body).forEach(([k, v], i) => { if (allowed.includes(k)) { sets.push(`${ident(k)} = @v${i}`); params["v" + i] = v; } });
    need(sets.length, 400, "Nothing to update");
    await q(`UPDATE ${table} SET ${sets.join(", ")} WHERE ${PK[table][0]} = @id`, params);
    return { ok: true };
  },
  async "POST skill"({ user, body }) {
    need(user && (user.fid === body.FreelancerID || user.role === "Admin"), 403, "Not allowed");
    await q("INSERT INTO Freelancer_Skill (FreelancerID, SkillID, ProficiencyLevel, YearsOfExperience) VALUES (@f, @s, @l, @y)",
      { f: body.FreelancerID, s: body.SkillID, l: body.ProficiencyLevel, y: body.YearsOfExperience });
    return { ok: true };
  },
  async "DELETE skill"({ user, url }) {
    const f = +url.searchParams.get("f"), s = +url.searchParams.get("s");
    need(user && (user.fid === f || user.role === "Admin"), 403, "Not allowed");
    await q("DELETE FROM Freelancer_Skill WHERE FreelancerID = @f AND SkillID = @s", { f, s });
    return { ok: true };
  },
  async "POST portfolio"({ user, body }) {
    need(user && (user.fid === body.FreelancerID || user.role === "Admin"), 403, "Not allowed");
    const r = (await pool()).request();
    ["FreelancerID", "CategoryID", "Title", "Description", "ToolsUsed", "ProjectURL", "Status"].forEach(k => r.input(k, body[k] ?? null));
    await r.execute("sp_AddPortfolioItem");
    return { ok: true };
  },
  async "PATCH portfolio"({ user, url, body }) {
    const id = +url.searchParams.get("id"); need(user && await ownsPortfolio(user, id), 403, "Not allowed");
    const allowed = ["CategoryID", "Title", "Description", "ToolsUsed", "ProjectURL", "Status"], sets = [], params = { id };
    Object.entries(body).forEach(([k, v], i) => { if (allowed.includes(k)) { sets.push(`${ident(k)} = @v${i}`); params["v" + i] = v; } });
    await q(`UPDATE Portfolio SET ${sets.join(", ")} WHERE PortfolioID = @id`, params);
    return { ok: true };
  },
  async "DELETE portfolio"({ user, url }) {
    const id = +url.searchParams.get("id"); need(user && await ownsPortfolio(user, id), 403, "Not allowed");
    await q("DELETE FROM Portfolio WHERE PortfolioID = @id", { id });
    return { ok: true };
  },
  async "POST project"({ user, body }) {
    need(user && (user.cid === body.ClientID || user.role === "Admin"), 403, "Not allowed");
    const r = (await pool()).request();
    r.input("ClientID", body.ClientID).input("CategoryID", body.CategoryID).input("Title", body.Title).input("Description", body.Description)
     .input("Budget", sql.Decimal(10, 2), body.Budget).input("Deadline", sql.Date, body.Deadline).input("SkillIDs", body.SkillIDs || null).output("NewProjectID", sql.Int);
    await r.execute("sp_RegisterProject");
    return { ok: true };
  },
  async "POST proposal"({ user, body }) {
    need(user && user.fid === body.FreelancerID, 403, "Only the freelancer can send this proposal");
    await q("INSERT INTO Proposal (ProjectID, FreelancerID, BidAmount, DeliveryDays, Message) VALUES (@p, @f, @b, @d, @m)",
      { p: body.ProjectID, f: body.FreelancerID, b: body.BidAmount, d: body.DeliveryDays, m: body.Message });
    return { ok: true };
  },
  async "POST accept-proposal"({ user, body }) {
    const owner = (await q("SELECT p.ClientID FROM Proposal pr JOIN Project p ON p.ProjectID = pr.ProjectID WHERE pr.ProposalID = @id", { id: body.ProposalID })).recordset[0];
    need(user && owner && (owner.ClientID === user.cid || user.role === "Admin"), 403, "Only the project owner can accept proposals");
    await (await pool()).request().input("ProposalID", body.ProposalID).output("NewAssignmentID", sql.Int).execute("sp_AcceptProposal");
    return { ok: true };
  },
  async "POST payment"({ user, body }) {
    const owner = (await q("SELECT p.ClientID FROM Assignment a JOIN Project p ON p.ProjectID = a.ProjectID WHERE a.AssignmentID = @id", { id: body.AssignmentID })).recordset[0];
    need(user && owner && (owner.ClientID === user.cid || user.role === "Admin"), 403, "Only the project owner can pay");
    await (await pool()).request().input("AssignmentID", body.AssignmentID).input("Amount", sql.Decimal(10, 2), body.Amount)
      .input("PaymentType", body.PaymentType).input("PaymentMethod", body.PaymentMethod).input("Status", "Paid").execute("sp_RecordPayment");
    return { ok: true };
  },
  async "POST pay-pending"({ user, body }) {
    const row = (await q(`SELECT p.ClientID, pay.PaymentType, a.AssignmentID FROM Payment pay JOIN Assignment a ON a.AssignmentID = pay.AssignmentID
                         JOIN Project p ON p.ProjectID = a.ProjectID WHERE pay.PaymentID = @id AND pay.Status = 'Pending'`, { id: body.PaymentID })).recordset[0];
    need(user && row && (row.ClientID === user.cid || user.role === "Admin"), 403, "Not allowed");
    await q(`UPDATE Payment SET Status = 'Paid', PaymentDate = CAST(GETDATE() AS DATE) WHERE PaymentID = @id;
             IF @type = 'Final' AND (SELECT OutstandingAmount FROM Assignment WHERE AssignmentID = @a) = 0
                UPDATE Assignment SET Status = 'Completed' WHERE AssignmentID = @a AND Status = 'Active';`, { id: body.PaymentID, type: row.PaymentType, a: row.AssignmentID });
    return { ok: true };
  },
  async "POST review"({ user, body }) {
    const a = (await q("SELECT a.FreelancerID, p.ClientID FROM Assignment a JOIN Project p ON p.ProjectID = a.ProjectID WHERE a.AssignmentID = @id", { id: body.AssignmentID })).recordset[0];
    need(user && a && ((body.ReviewerRole === "Client" && a.ClientID === user.cid) || (body.ReviewerRole === "Freelancer" && a.FreelancerID === user.fid)), 403, "Not allowed");
    await q("INSERT INTO Review (AssignmentID, ReviewerRole, Rating, Comments) VALUES (@a, @r, @n, @c)",
      { a: body.AssignmentID, r: body.ReviewerRole, n: body.Rating, c: body.Comments || null });
    return { ok: true };
  },
  async "PATCH complaint"({ user, url, body }) {
    need(user?.role === "Admin", 403, "Admins only");
    await q(`UPDATE Complaint SET Status = @s, HandledByAdminID = ISNULL(HandledByAdminID, @adm),
             ResolvedDate = CASE WHEN @s IN ('Resolved','Dismissed') THEN ISNULL(ResolvedDate, IIF(CAST(GETDATE() AS DATE) < CreatedDate, CreatedDate, CAST(GETDATE() AS DATE))) END
             WHERE ComplaintID = @id`, { s: body.Status, adm: user.adm, id: +url.searchParams.get("id") });
    return { ok: true };
  },
  async "POST admin/update"({ user, body }) {
    need(user?.role === "Admin", 403, "Admins only");
    const { table, key, col, value } = body;
    need(PK[table], 400, "Unknown table");
    need((await columns(table)).includes(col) && !PK[table].includes(col) && !(READ_ONLY[table] || []).includes(col), 400, "That column cannot be edited");
    const params = { v: value === "" || value === "NULL" ? null : value };
    await q(`UPDATE ${ident(table)} SET ${ident(col)} = @v WHERE ${whereKey(table, key, params)}`, params);
    return { ok: true };
  },
  async "POST admin/delete"({ user, body }) {
    need(user?.role === "Admin", 403, "Admins only");
    need(PK[body.table], 400, "Unknown table");
    const params = {};
    await q(`DELETE FROM ${ident(body.table)} WHERE ${whereKey(body.table, body.key, params)}`, params);
    return { ok: true };
  }
};

export default async (req) => {
  const url = new URL(req.url);
  const path = url.pathname.replace(/^.*\/(\.netlify\/functions\/)?api\/?/, "");
  const route = routes[`${req.method} ${path}`];
  if (!route) return json(404, { error: "Not found" });
  try {
    const body = ["POST", "PATCH", "PUT"].includes(req.method) ? await req.json().catch(() => ({})) : {};
    const user = verify((req.headers.get("authorization") || "").replace(/^Bearer /, ""));
    return json(200, await route({ user, body, url }));
  } catch (e) {
    if (e instanceof HttpError) return json(e.status, { error: e.message });
    // SQL Server CHECK / FK / trigger messages are safe and useful to show
    const msg = e.originalError?.info?.message || e.message || "Server error";
    return json(e.number ? 400 : 500, { error: msg });
  }
};
