# Wolverine Lab Portal (BadgerCTF)

English | [简体中文](README.zh-CN.md)

Wolverine (the platform that powers the BadgerCTF product site) delivers hands-on computing labs entirely through the browser. The stack clones per-learner containers from Proxmox VE templates, provisions secure SSH sessions through Apache Guacamole, and wraps everything in a modern Next.js experience for learners and instructors. The Go backend orchestrates lifecycle, access control, and telemetry so universities can launch authentic infrastructure labs without maintaining fragile classroom hardware.

The current production release mirrors the positioning on the [BadgerCTF marketing site](./product-site) while staying aligned with the open-source code in this repository.

---

## 🚀 Product highlights

- **Instant labs anywhere** – learners authenticate via SSO and reach a ready-to-use Linux or Windows environment in ~38 seconds (measured from the product site launch metrics).
- **Zero local configuration** – all labs run inside isolated LXC containers or VMs; no VPN, SSH client, or software installation is required.
- **Real infrastructure fidelity** – experiments execute on real kernels, networks, and storage backed by Proxmox VE so students can practice enterprise-grade scenarios.
- **Instructor empowerment** – faculty curate labs with Markdown, assign Proxmox templates per activity, monitor progress, and reset environments from a unified portal.
- **Integrated services** – out-of-the-box connectors for LDAP/Active Directory, Apache Guacamole, and Proxmox VE plus optional OpenAI-powered lab assistance.
- **Operational guardrails** – background jobs recycle idle instances, reconcile database state, and expose health endpoints for Kubernetes or Compose orchestration.

## 🧰 Platform capabilities (from code)

| Area | What ships in this repo |
| --- | --- |
| Identity & access | LDAP/AD login with automatic role syncing, JWT cookies, and optional cookie domain scoping |
| Lab lifecycle | `LabHandler` + `LabLXCService` automate cloning, boot, IP discovery, Guacamole connection creation, and rebuild/reset flows |
| Content management | Instructor UI for CRUD on labs with Markdown bodies, template IDs, publish/hide toggles, and student instance resets |
| Telemetry | Dedicated Go service (`wolverine-telemetry`) for lab analytics and feature flagging, exposed over HTTP at port 8090 |
| Frontend experience | Next.js 14 app with terminal panel, draggable split panes, instructor dashboards, and AI mentor integration |
| Ops & tooling | Docker Compose environment (backend, frontend, telemetry, PostgreSQL), Makefile helpers, migration-on-start database layer |

## 🏗️ Reference architecture

```
┌──────────────┐        HTTPS         ┌────────────────────────┐
│ Student/Staff│ ───────────────────▶│ Next.js Frontend (app/) │
└──────────────┘                     └──────────┬──────────────┘
                                                │ REST / WebSocket
                                                ▼
                                     ┌──────────────────────────┐
                                     │ Go API (cmd/api)         │
                                     │ Auth, Labs, Guacamole    │
                                     ├─────────┬────────────────┤
                                  DB CRUD      │ Integrations
                                     ▼         ▼
                          ┌────────────────┐  ┌────────────────────────┐
                          │ PostgreSQL     │  │ Proxmox VE · Guacamole │
                          │ (docker svc)   │  │ LDAP/AD · NFS course FS │
                          └────────────────┘  └────────────────────────┘
                                                ▲
                                                │ Events & metrics
                                                ▼
                                     ┌──────────────────────────┐
                                     │ Telemetry Service (Go)   │
                                     │ Feature flags · analytics│
                                     └──────────────────────────┘
```

## 📁 Repository layout

```
backend/       Go services (API, telemetry) and domain logic
frontend/      Next.js 14 application, shared components, AI mentor integrations
docker/        Helper scripts, init SQL, Dockerfiles
product-site/  Marketing site assets referenced in this README
docs/          Architecture, API, deployment, troubleshooting guides
scripts/       Operational automation and diagnostics
```

## ⚙️ Prerequisites

- Docker Engine 20.10+ and Docker Compose v2
- Access to production integrations:
  - **Proxmox VE** cluster (API token, node name, template IDs)
  - **Apache Guacamole** instance (HTTP(S) endpoint, admin credentials)
  - **LDAP/Active Directory** service (bind DN with search rights)
- Optional: NFS share for course materials mounted at `/srv/wolfctf/course` on the host (mapped into the backend container)

> PostgreSQL, the primary API, telemetry, and the Next.js frontend all ship inside this repository's Compose stack.

## 🛠️ Configuration

1. Copy the environment template and populate values:

   ```bash
   cp .env.example .env
   # Fill in PVE, Guacamole, LDAP, JWT, telemetry, and OpenAI settings as needed
   ```

2. Key environment variables referenced by the codebase:

   | Category | Variables |
   | --- | --- |
   | Server | `SERVER_PORT`, `JWT_SECRET`, `COOKIE_DOMAIN` (optional for multi-domain deployments) |
   | Database | `DATABASE_URL` **or** `DB_*` fields used by Compose defaults |
   | LDAP | `LDAP_HOST`, `LDAP_BASE_DN`, `LDAP_STUDENT_DN`, `LDAP_FACULTY_DN`, bind credentials |
   | Proxmox | `PVE_API_BASE`, `PVE_TOKEN_ID`, `PVE_TOKEN_SECRET`, `PVE_LXC_TEMPLATE_ID`, `PVE_NODE` |
   | Guacamole | `GUAC_BASE`, `GUAC_PUBLIC_URL`, `GUAC_USERNAME`, `GUAC_PASSWORD` |
   | Frontend | `NEXT_PUBLIC_API_URL`, `NEXT_PUBLIC_GUAC_URL`, `NEXT_PUBLIC_TELEMETRY_URL` |
   | AI mentor (optional) | `OPENAI_API_KEY`, `OPENAI_MODEL`, `LAB_HELP_PROMPT`, `LAB_HELP_MAX_TOKENS` |

## ▶️ Quick start (Docker Compose)

```bash
# Build and launch the full stack
docker compose up --build

# Subsequent runs
docker compose up -d

# Check container status
docker compose ps
```

Default endpoints:

- Frontend: <http://localhost:3000>
- Backend API: <http://localhost:8088>
- Telemetry service: <http://localhost:8090>
- Health check: <http://localhost:8088/health>

Compose does **not** spin up Proxmox, Guacamole, or LDAP emulators; connect to your institutional services for end-to-end flows.

## 💻 Development workflow

- **All services**: `make dev` boots the Compose stack with backend, frontend, PostgreSQL, telemetry, and helper services.
- **Backend API**:
  ```bash
  cd backend
  GO_ENV=development DATABASE_URL="postgres://..." go run ./cmd/api
  ```
- **Telemetry service**:
  ```bash
  cd backend
  GO_ENV=development TELEMETRY_DATABASE_URL="postgres://..." go run ./cmd/telemetry
  ```
- **Frontend**:
  ```bash
  cd frontend
  npm install
  NEXT_PUBLIC_API_URL=http://localhost:8088 npm run dev
  ```
- **Database access**: `docker compose exec postgres psql -U wolverine -d wolverine`
- **Testing**: `make test` (runs Go + Next.js suites); `make lint` for static analysis.

## 📚 Documentation

- [Development workflow](./DEVELOPMENT.md)
- [System architecture](./docs/ARCHITECTURE.md)
- [API reference](./docs/API.md)
- [Deployment guide](./docs/DEPLOYMENT.md)
- [Troubleshooting](./docs/TROUBLESHOOTING.md)
- [Current LXC implementation status](./docs/CURRENT_IMPLEMENTATION.md)

## 🤝 Community & support

- File issues or submit pull requests—remember to update documentation and run the relevant checks first.
- Security disclosures: contact `security@example.com` (use encrypted channels for sensitive details).
- For enterprise inquiries, see the product messaging in [`product-site/`](./product-site) or reach out via the marketing contact flow.

---

BadgerCTF and Wolverine are maintained by the same team—thank you for helping us deliver immersive, infrastructure-grade education to every student.
