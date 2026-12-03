# Neural Gig – AI Projects & Services Freelancing Platform

PUSL2019 Information Management & Retrieval · Coursework C1 · Group Neural Gig
(Nethuli Fernando, Sashen Liyanage, Tashma Wenalya, Minon Meedeniya, Sandes Gunathilake, Sonali Niroshini)

## Folders

| Folder | Contents |
|---|---|
| `sql/` | Microsoft SQL Server Express scripts. Run **`FreelanceDB_Full.sql`** in SSMS (F5) to build everything. |
| `site/` | Dark-mode website for Netlify. Drag this folder onto Netlify to deploy it (see `site/README.md`). |
| `server/` | API server for your PC. It connects the website to SQL Server Express through ngrok (see `server/README.md`). |

## SQL scripts

| File | What it does |
|---|---|
| `01_schema.sql` | Creates the FreelanceDB database, its 17 tables and their indexes |
| `02_programmability.sql` | Creates 6 functions, 5 triggers, 5 views and 8 stored procedures |
| `03_sample_data.sql` | Inserts 367 rows, dated December 2026 onward (the admins joined on 30 Nov 2026) |
| `04_demo_queries.sql` | Tests and reports used in the presentation (all rolled back, so it can be re-run) |
| `05_app_login.sql` | Creates the SQL login used by the website's live mode |
| `FreelanceDB_Full.sql` | Files 01 + 02 + 03 in one script |

Requires SQL Server 2017 or later (Express is fine).

## Run it on your PC

1. Install Node.js 20+ and SQL Server Express (2017 or later).
2. Double-click `server/setup.bat`. It builds FreelanceDB, writes `server/.env` and installs the server.
3. Double-click `server/start.bat`, then open **http://localhost:3000**.
   The banner should say *Connected to the live FreelanceDB database*.

## Demo logins

* **Admins:** `firstname.surname@neuralgig.com` (for example `nethuli.fernando@neuralgig.com`), password `Admin@2026`
* **Clients:** for example `amara.diallo@dakarecom.com`, password `Demo@2026`
* **Freelancers:** use **Continue with Google**. Henrik Lind also has an email login: `henrik.lind@gmail.com` / `Demo@2026`

These are demo accounts for testing the coursework only. The passwords are not used anywhere real.

