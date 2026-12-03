# Neural Gig API server

This small Node.js server runs on the same PC as SQL Server Express. The Netlify website calls it through an ngrok tunnel.

```
Netlify website  →  https://<name>.ngrok-free.dev/api  →  ngrok  →  this server (port 3000)  →  SQL Server Express (FreelanceDB)
```

## Quick way (Windows)

1. Install **Node.js 20+** (nodejs.org) if you don't have it.
2. Double-click **setup.bat**. Type your SQL Server login (Enter = `sa`) and password. It builds FreelanceDB from `database/FreelanceDB_Full.sql`, writes `.env` and runs `npm install`.
3. Double-click **start.bat**. It opens the API server and ngrok (`bulldog-player-granny.ngrok-free.dev`), then shows `/api/health` in your browser.

If setup.bat says sqlcmd is missing, open `database/FreelanceDB_Full.sql` in SSMS, press F5, then run setup.bat again and answer N when it asks to build the database.

## Manual way

### One-time setup

1. **Database.** In SSMS, run `sql/FreelanceDB_Full.sql`, then `sql/05_app_login.sql`.
2. **Let SQL Server accept the app's login.**
   * In SSMS, right-click the server → Properties → Security, choose **SQL Server and Windows Authentication mode**, then restart the SQL Server service.
   * Open SQL Server Configuration Manager → SQL Server Network Configuration → Protocols for SQLEXPRESS. Enable **TCP/IP**. Under IP Addresses → IPAll, set **TCP Port = 1433** and clear **TCP Dynamic Ports**. Restart the service.
3. **Install Node.js 20 or later** from nodejs.org.
4. In this `server` folder:
   ```
   copy .env.example .env      (macOS/Linux: cp .env.example .env)
   npm install
   npm start
   ```
   Open http://localhost:3000/api/health. You should see `{"ok":true,"db":"FreelanceDB",...}`.

### Every time you present

1. `npm start` in this folder.
2. In a second terminal: `ngrok http 3000`
3. If the ngrok link has changed, update the `API_BASE` line in `site/js/config.js` (keep `/api` on the end) and redeploy the site to Netlify.

On a free ngrok plan the link usually changes every time ngrok restarts. A free **static domain** (ngrok dashboard → Domains) keeps it fixed: `ngrok http --url=<your-domain> 3000`.

If the server or tunnel is off, the website automatically shows the built-in demo data and says that the live database is offline.
