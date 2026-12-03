/* =====================================================================
   Neural Gig - site configuration
   ---------------------------------------------------------------------
   GOOGLE_CLIENT_ID
     Paste an OAuth 2.0 "Web application" client ID from Google Cloud
     Console (APIs & Services > Credentials). Add your Netlify URL
     (e.g. https://neural-gig.netlify.app) to "Authorised JavaScript
     origins". Leave it empty to use the built-in demo Google chooser.

   USE_API
     true  -> live mode: every read/write goes to API_BASE, the Neural Gig
              API server (server/ folder) running on your PC beside SQL
              Server Express and shared through ngrok. If it can't be
              reached, the site falls back to demo data automatically.
     false -> demo mode only: a copy of the sample data (js/data.js),
              changes saved in the browser.
   ===================================================================== */
window.APP_CONFIG = {
  GOOGLE_CLIENT_ID: "",
  USE_API: true,
  // The API server on this laptop (server folder -> start.bat or npm start).
  // To use ngrok instead: "https://bulldog-player-granny.ngrok-free.dev/api"
  API_BASE: "http://localhost:3000/api",
  // "today" used by demo mode. The sample data runs from Dec 2026 onward.
  TODAY: new Date().toISOString().slice(0, 10)
};
