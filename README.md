# NetWatch — Pre-Development Pack

**Status:** Draft baseline · **Version:** 1.0 · **Date:** 15 December 2026  
**Product:** Open-Source Network Quality Monitoring Platform  
**Deployment:** Self-hosted, agent-based

## Package contents

| File | Purpose |
|---|---|
| `docs/00-project-charter.md` | Vision, goals, boundaries and constraints |
| `docs/01-prd.md` | Product Requirements Document |
| `docs/02-srs.md` | Software Requirements Specification with stable requirement IDs |
| `docs/03-ux-ui-design-system.md` | Information architecture, screens, components, tokens and accessibility |
| `docs/04-system-architecture.md` | Architecture, runtime flows, deployment and failure handling |
| `docs/05-agent-specification.md` | Agent lifecycle, collectors, scheduling, metrics and local queue |
| `docs/06-api-contract.md` | REST conventions, endpoints, payloads, errors and realtime events |
| `api/openapi.yaml` | Machine-readable REST API starter contract |
| `docs/07-data-model.md` | Entity relationships, storage semantics, indexes and retention |
| `database/001_initial_schema.sql` | Initial PostgreSQL schema for the first vertical slice |
| `docs/08-security-threat-model.md` | Trust boundaries, threats, mitigations and privacy |
| `docs/09-test-and-validation-plan.md` | Unit, integration, network-scenario, E2E and release tests |
| `docs/10-roadmap-and-backlog.md` | Milestones, epics, issues and implementation order |
| `docs/11-devops-release-operations.md` | Environments, CI, deployment, backup and release |
| `docs/12-contribution-and-governance.md` | Branching, commits, PR, issue and community rules |
| `docs/13-architecture-decision-records.md` | Explicit design decisions and open questions |
| `docs/14-before-coding-checklist.md` | Approval and technical-spike checklist |
| `docs/15-user-flows-and-wireframes.md` | Core journeys and low-fidelity page wireframes |
| `docs/16-metrics-dictionary.md` | Canonical metric formulas, units and status semantics |
| `docs/17-requirements-traceability.md` | Traceability from product outcomes to tests and backlog |
| `docs/18-glossary-and-open-decisions.md` | Shared terminology and decisions to validate |
| `docs/19-validation-status.md` | What was checked in this package and what still requires runtime validation |
| `design/tokens.json`, `design/tokens.css` | UI design tokens |
| `operations/.env.example` | Example environment variables |
| `.gitignore`, `LICENSE` | Repository bootstrap files |

## Local foundation setup (PowerShell)

Run from `C:\Users\user\NetWatch_PreDevelopment_Pack_v1.0`:

```powershell
Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"
docker info
Copy-Item .env.example .env
docker compose config
docker compose up -d db
docker compose ps
Set-Location backend
npm install
npm run migrate
npm run dev
```

In a second terminal:

```powershell
Set-Location C:\Users\user\NetWatch_PreDevelopment_Pack_v1.0\frontend
npm install
npm run dev
```

Checks:

```powershell
Set-Location C:\Users\user\NetWatch_PreDevelopment_Pack_v1.0\backend
npm run typecheck
npm test
npm run build
Set-Location ..\frontend
npm run typecheck
npm run build
```

Stop PostgreSQL with `docker compose stop db`. `docker compose down` preserves the named volume; do not use `docker compose down -v` unless local database data should be deleted.

## Recommended reading order

1. Project Charter → PRD → SRS.
2. Architecture → Agent Specification → API Contract → Data Model.
3. UX/UI Design System → Security → Test Plan.
4. Roadmap → DevOps/Operations → Contribution/Governance.
5. Review ADRs, user flows, metrics dictionary and traceability matrix; complete the pre-coding checklist.

## Baseline decisions

- **Product focus:** network quality monitoring, historical performance analysis and connectivity diagnostics. NetWatch is not an IDS, vulnerability scanner, packet sniffer or router configuration manager.
- **Architecture:** React dashboard + Node.js/Express API + Python agent + PostgreSQL.
- **Agent queue:** SQLite durable queue is specified for V1. The first vertical slice may prove direct ingestion first, but the queue must be added before broad use where measurement loss during server outages is unacceptable.
- **MVP monitor types:** ICMP Echo and DNS. TCP and HTTP/HTTPS come after the first data pipeline is stable.
- **Deployment:** self-hosted Docker Compose. Hosted SaaS and billing are out of scope.
- **Trust model:** operators monitor only networks they own or are authorized to monitor. Agents execute typed probes only; the server never sends arbitrary shell commands.
- **Metric terminology:** use `RTT variation` for the MVP statistic, not standards-conformant RTP jitter or IP Packet Delay Variation.
- **API contract:** OpenAPI 3.1.1 starter document for practical tool compatibility. It is intentionally a subset of the human-readable API contract and must be expanded/validated before implementation is considered contract-complete.

## License note

Apache License 2.0 is the proposed license and the canonical license text is included. Before publishing, confirm the copyright holder, contributor policy, third-party dependency notices and whether the project should use a `NOTICE` file. Add the final copyright statement where appropriate.

## Important implementation rule

Build one **vertical slice** first:

`one user → one site → one enrolled agent → one ICMP monitor → one real result persisted in PostgreSQL → one history chart`.

Do not build every dashboard page or every collector in parallel.

## Status and change control

This pack is a proposed baseline, not evidence that NetWatch has been implemented or tested. Requirements become approved only after review. Change material architecture decisions through an ADR and update affected documents. Keep requirement IDs stable so issues, PRs and tests can refer to them.

## External references

- [OpenAPI Specification](https://spec.openapis.org/oas/latest.html) — API contract standard.
- [OWASP SSRF Prevention Cheat Sheet](https://cheatsheetseries.owasp.org/cheatsheets/Server_Side_Request_Forgery_Prevention_Cheat_Sheet.html) — outbound target validation and DNS rebinding considerations.
- [W3C WCAG 2.2 overview](https://www.w3.org/WAI/standards-guidelines/wcag/) — accessibility target.
- [OpenTelemetry Metrics Data Model](https://opentelemetry.io/docs/specs/otel/metrics/data-model/) — metric semantics and future interoperability.
- [RFC 3393](https://www.rfc-editor.org/rfc/rfc3393) — IP Packet Delay Variation, useful for distinguishing standardized delay-variation metrics from the MVP statistic.
- [PostgreSQL table partitioning](https://www.postgresql.org/docs/current/ddl-partitioning.html) — future option for high-volume history.
