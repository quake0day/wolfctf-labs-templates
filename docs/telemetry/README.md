# Wolverine Telemetry & Activity Logging

This module adds an end-to-end telemetry pipeline for Wolverine's WolfCTF-style labs. It collects the minimum teaching-oriented data that enables teachers to audit student progress, debug blockers, and ensure fair assessments while meeting privacy expectations (FERPA-ready).

## Architecture Overview

```
+--------------------+        +-------------------+        +--------------------+
| Next.js Frontend   |  --->  | Telemetry Service |  --->  | PostgreSQL (shared)|
|  - telemetry.ts    |        |  (Go, Gin)        |        |  actor/session/event
|  - Telemetry UI    |        |                   |        |  tables             |
+--------------------+        +-------------------+        +--------------------+
          |                               ^                         |
          |                               |                         |
          v                               |                         v
  Wolverine backend API  <--------------- |            Faculty dashboards
  (auth & reporting)                      |            /api/telemetry/*
```

### Components

- **Telemetry ingestion service** (`backend/cmd/telemetry`)
  - Runs as an independent Docker container (`wolverine-telemetry`).
  - Accepts JSON batches on `POST /v1/collect` with actor, session, and event payloads.
  - Applies real-time redaction (flags, secrets, SSH keys) and hashes submitted flags with a per-install salt.
  - Stores events in shared PostgreSQL tables (`telemetry_actors`, `telemetry_sessions`, `telemetry_events`).
  - Optional API key & CORS enforcement.

- **Go backend extensions**
  - New data access helpers in `internal/database` automatically provision telemetry tables and provide overview/timeline queries.
  - Faculty-only REST endpoints (`/api/telemetry/overview`, `/api/telemetry/students/:id/events`).

- **Frontend instrumentation**
  - `lib/telemetry.ts` lightweight client similar to Google Analytics: manages browser session ID, posts page views and session lifecycle events.
  - `TelemetryInitializer` React component automatically wires into every page to track route changes and session end.
  - Faculty dashboard page (`/telemetry`) exposes aggregated views and per-student timelines.

- **Container-side hook**
  - `scripts/telemetry/install_audit.sh` installs a Bash audit hook that streams redacted terminal commands via syslog (`wolfctf_cmd`). Hook logic mirrors the MVP redaction rules.

## Data Model (MVP)

| Table                | Purpose                                                    |
|----------------------|------------------------------------------------------------|
| `telemetry_actors`   | Unique student+course+lab combinations (with container ctx) |
| `telemetry_sessions` | Guacamole/web session metadata with timestamps & IP         |
| `telemetry_events`   | Normalised event log (session/container/file/test/etc)      |

Every event stores:
- `actor_id`, `session_id`
- `event_type` (`session`, `command`, `file`, `build`, `test`, `submission`, `ui`, etc.)
- `action` (start/end/exec/pass/fail…)
- `ts`, `severity`, `lab_step`
- JSON `details` for structured metadata (argv, exit_code, hashes, etc.)

Indexes make time-range and actor lookups fast. Retention policies can be implemented via cron/SQL once course requirements are defined.

## Privacy & Compliance

- **Real-time redaction:** Sensitive tokens, WolfCTF flags, SSH keys, and passwords are masked before storage. Flag submissions become `sha256:salt+flag`.
- **Minimal scope:** Only course/lab related behaviour is collected. Browser telemetry focuses on page and session metadata—no keystroke or full video capture.
- **Sessionised storage:** Each event is tied to actor+session for auditability with explicit `start/end` events, supporting retention and student export tooling.
- **Configurable salt & access:** `TELEMETRY_FLAG_SALT`, `TELEMETRY_ALLOW_ORIGINS`, optional `TELEMETRY_API_KEY` env variables control deployment behaviour. When the API key is enabled, expose it to the frontend via `NEXT_PUBLIC_TELEMETRY_API_KEY` so browser posts include the required `X-Telemetry-Key` header.

## Teacher Workflow

1. Faculty logs into Wolverine as usual.
2. Navigate to **Telemetry** in the portal to view:
   - Overview table (sorted by most recent activity) with event counts and last commands.
   - Detailed per-student timeline with raw (redacted) JSON payloads for debugging.
3. CSV/JSON export can be added later by reusing the existing DB helpers.

## Deployment

- **Docker Compose** adds `wolverine-telemetry` container and exposes port 8090 (dev) or `/telemetry-api` via Nginx (prod).
- Frontend uses `NEXT_PUBLIC_TELEMETRY_URL` to post events; production defaults to the proxied path. Set `NEXT_PUBLIC_TELEMETRY_API_KEY` if the ingestion service requires the API key header.
- Ensure `TELEMETRY_FLAG_SALT` is set per term. Optionally set `TELEMETRY_ALLOW_ORIGINS` to restrict browser origins.
- Install `scripts/telemetry/install_audit.sh` in base LXC images to start command capture.

## Extensibility Roadmap

- **Phase 2**: Stream net/exec telemetry (eBPF), attach build/test wrappers, track hints usage in the UI.
- **Phase 3**: Add retention jobs, CSV export, anomaly detection, and alerting on repeated failures or suspicious behaviour.
- **Optional**: Toggle short-lived Guacamole session recording during high-stakes exams, stored separately with explicit retention limits.

This telemetry stack delivers an MVP that mirrors Google Analytics-like ease of instrumentation while satisfying WolfCTF-specific compliance requirements.
