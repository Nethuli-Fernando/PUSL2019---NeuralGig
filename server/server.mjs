/* =====================================================================
   Neural Gig - API server for your PC
   Runs next to SQL Server Express and serves the website's /api routes.
   Share it with ngrok:   ngrok http 3000
   Then put  https://<your-ngrok-name>.ngrok-free.dev/api  in site/js/config.js
   ===================================================================== */
import http from "node:http";
import handler from "./api-core.mjs";
import { readFile } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";

const SITE = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..", "site");
const TYPES = { ".html": "text/html; charset=utf-8", ".css": "text/css", ".js": "text/javascript",
  ".mjs": "text/javascript", ".json": "application/json", ".svg": "image/svg+xml", ".png": "image/png",
  ".jpg": "image/jpeg", ".ico": "image/x-icon", ".webp": "image/webp" };

const PORT = +(process.env.PORT || 3000);
const ORIGIN = process.env.ALLOWED_ORIGIN || "*";   // e.g. https://neural-gig.netlify.app

const cors = {
  "Access-Control-Allow-Origin": ORIGIN,
  "Access-Control-Allow-Methods": "GET, POST, PATCH, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Content-Type, Authorization, ngrok-skip-browser-warning",
  "Access-Control-Max-Age": "86400"
};

http.createServer(async (req, res) => {
  if (req.method === "OPTIONS") { res.writeHead(204, cors); return res.end(); }
  if (!req.url.startsWith("/api")) {
    const rel = decodeURIComponent(req.url.split("?")[0]).replace(/^\/+/, "") || "index.html";
    const file = path.resolve(SITE, rel);
    if (!file.startsWith(SITE)) { res.writeHead(403); return res.end(); }
    try {
      const data = await readFile(file);
      res.writeHead(200, { "Content-Type": TYPES[path.extname(file).toLowerCase()] || "application/octet-stream" });
      return res.end(data);
    } catch {
      res.writeHead(404, { "Content-Type": "text/plain" });
      return res.end("Not found");
    }
  }
  const chunks = [];
  for await (const c of req) chunks.push(c);
  const body = Buffer.concat(chunks);
  const headers = {};
  if (req.headers["content-type"]) headers["content-type"] = req.headers["content-type"];
  if (req.headers.authorization) headers.authorization = req.headers.authorization;
  try {
    const out = await handler(new Request(`http://localhost${req.url}`, {
      method: req.method, headers, body: ["GET", "HEAD", "DELETE"].includes(req.method) || !body.length ? undefined : body
    }));
    res.writeHead(out.status, { ...cors, "Content-Type": "application/json" });
    res.end(await out.text());
    console.log(new Date().toISOString().slice(11, 19), req.method, req.url, out.status);
  } catch (e) {
    console.error(e);
    res.writeHead(500, { ...cors, "Content-Type": "application/json" });
    res.end(JSON.stringify({ error: "Server error" }));
  }
}).listen(PORT, () => console.log(`Neural Gig API on http://localhost:${PORT}/api  (health: /api/health)`));
