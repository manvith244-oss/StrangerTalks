# Hosting, Clean URL & Free Keep-Alive Setup ($0/month)

Plain-English guide to keep StrangerTalks awake, fast, and easy to move
between hosting providers without touching application code.

## 1. Which health URL to use

| Endpoint | Touches DB? | Touches session? | Best use |
| --- | --- | --- | --- |
| `GET /health` | No | No | Free external keep-alive pingers (every 10 min) |
| `GET /health/live` | No | Yes | Same lightweight process check (existing alias) |
| `GET /health/ready` | Yes (`SELECT 1`) | Yes | Platform deploy/readiness check only (low frequency) |
| `GET /health/version` | No | Yes | Verify which `RENDER_GIT_COMMIT` SHA is live |

Both `/health` and `/health/live` return `200 OK` with `{"status":"live"}`
and suppress routine `:info` request logs so logs stay readable.

## 2. Stop free-tier sleep (free external pinger)

Free hosts (such as Render Free) sleep after ~15 minutes with no HTTP traffic.
To keep the app warm at **$0/month**:

1. Pick any free HTTPS monitor: **cron-job.org**, **UptimeRobot**, or **Better Stack**.
2. Create a single HTTP monitor with:
   - **Method:** `GET`
   - **URL:** `https://<YOUR_PHX_HOST>/health`
   - **Interval:** every **10 minutes** (keeps it inside the 15-min window with headroom)
   - **Expected status:** `200`
   - **Timeout:** `30 seconds` (allows a cold start to finish cleanly)
3. **Do not** point the 10-minute pinger at `/health/ready`, so you avoid waking
   or counting unnecessary queries against your PostgreSQL database.
4. *(Render tip)* Set Render's internal **Health Check Path** to `/health/ready`
   so bad deploys without DB connectivity fail fast during rollouts.

## 3. Clean URL & swapping hosts later

Nothing in the Elixir code hardcodes a domain. To rename your Render URL
(e.g., `strangertalks-phoenix.onrender.com` -> `strangertalks.onrender.com`)
or move to another host (Fly.io, Koyeb, Railway):

1. Rename/create the web service (Docker build using the root `Dockerfile`,
   exposing `PORT`, running `PHX_SERVER=true`).
2. Update these environment variables in the host dashboard:
   - `PHX_HOST` — bare hostname, no `https://` (e.g., `strangertalks.onrender.com`)
   - `DATABASE_URL` — Supabase PostgreSQL TLS URL (no `sslmode` override params)
   - `SECRET_KEY_BASE` — 64-byte secret (`mix phx.gen.secret`)
   - `GOOGLE_OAUTH_REDIRECT_URI` — only if Google Continuity is enabled
3. Point your external 10-minute pinger at the new `https://<PHX_HOST>/health`.
4. Retire any legacy redirect service (such as the old Node bridge) once cut over.

## 4. Automated PostgreSQL -> R2 Backups

- Workflow: `.github/workflows/postgres-r2-backup.yml`
- Schedule: daily at `02:17 UTC` (read-only `pg_dump` from Supabase -> Cloudflare R2,
  verified by restoring into a scratch PostgreSQL 17 container).
- Manual trigger: restricted to `manvith244-oss` on `refs/heads/main`.
- **Important GitHub gotcha:** GitHub auto-disables scheduled workflows after
  **60 days with no commits**. If backups stop, re-enable the workflow in
  *Actions -> StrangerTalks PostgreSQL R2 Backup -> Enable workflow* and run a
  manual `workflow_dispatch` test on `main`.
