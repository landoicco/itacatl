# AGENTS.md

Instructions for AI coding assistants working on this repository. They are tool-agnostic: any assistant that reads `AGENTS.md` gets the same rules, and none of them is required to work on the project. Human contributors may find them useful too.

## Project

Portfolio project **itacatl**. A multi-tenant marketplace (Spring Boot + React + PostgreSQL) where small businesses such as *fondas* publish dynamic menus and customers browse them; reserving food for pickup is still to come. The infrastructure is ready to deploy to AWS with Terraform, not applied yet.

Start with "Where we are" below. Then read these before planning any feature or infrastructure work:

- `docs/product-spec.md`: product scope, domain rules, order flow.
- `docs/infra-plan.md`: AWS architecture, cost rules, work phases.

The goal is learning: every technical choice should be one the maintainer can defend in an interview. Explain trade-offs and prefer well-known, production-grade patterns over clever shortcuts.

## Where we are
- At the start of a session, read "Now" in docs/roadmap.md.
- At the end of every step, update it.
- Before proposing something, check docs/decisions.md (and docs/adr/, if present): it may already be decided, rejected or deferred.

## Layout

- `backend/`: Spring Boot 4 (Java 21), Maven, Flyway, JPA. Package root `dev.licaza.itacatl`.
- `frontend/`: React 19, TypeScript, Vite, Tailwind, Vitest.
- `docker-compose.yml` + `.env` (git-ignored, copied from `.env.example`): local full stack (database, backend, frontend).
- `infra/`: Terraform for AWS: stacks (`bootstrap/` first, then `envs/prod/`) built from `modules/`. Ready but not deployed. See `docs/terraform.md`.
- `nix/`: packages the flake defines itself (`terraform.nix`).
- `docs/`: specs, plans, and ADRs in `docs/adr/`.

## Environment

The toolchain is defined in `flake.nix` and entered with `nix develop`. It holds only what the project needs to build and run; AI assistants are not part of it, so each developer brings their own, or none.

- When the project needs a tool (a language, a CLI, a database client), add it to `flake.nix` instead of installing it globally, and say which one you added. A tool for one part of the repo goes in that part's list (`backendTools`, `frontendTools`, `infraTools`), so its CI job gets it too; anything else goes in `tools`.
- Prefer packages from `nixpkgs`. Look a name up with `nix search nixpkgs <name>` before adding it.
- After changing `flake.nix`, the shell must be re-entered (`exit`, then `nix develop`) for the tool to appear; tell the developer when that is needed.
- `flake.lock` pins the versions: commit it together with `flake.nix`.
- Start the assistant from inside `nix develop`, so the commands below find the pinned JDK, Maven, Node and Terraform.

## Commands

Backend (from `backend/`):

- `mvn verify`: build and run all tests. `spotless:check` runs in the `compile` phase, so unformatted code fails the build.
- `mvn spotless:apply`: format Java (google-java-format) and `pom.xml`.
- `mvn test -Dtest=ClassName`: run a single test class.

Frontend (from `frontend/`, run `npm ci` first):

- `npm run lint`, `npm run build`, `npm test -- --run`.
- `npm run format`: Prettier.

Infrastructure (from `infra/`), none of which needs AWS credentials:

- `terraform -chdir=<stack or module> init -backend=false`, then `validate` and `test` (mocked AWS provider).
- `terraform fmt -recursive`, `tflint --recursive`.
- `terraform-docs .`: regenerates the inputs and outputs tables in each module's README; run it after changing a module's variables or outputs.
- Never `plan`, `apply` or `destroy`: they need AWS, and the maintainer runs them.

Full stack: `docker compose up --build`, app at `http://localhost:3000`.

Format every file you edit (`mvn spotless:apply`, `npm run format`, `terraform fmt`) before handing the change over; CI fails on unformatted code.

## Conventions

- **Language:** everything committed (code, comments, docs, commit messages, PR descriptions) is in English.
- **Docs in every PR:** each PR updates the docs it affects (README, `docs/`, ADRs), so `main` and its documentation never drift apart. A mechanism that gets added (a library, a pattern, a safety net) gets a guide in `docs/` explaining why it is there, how it is wired in and how to extend it. `docs/roadmap.md` is updated too: what was done, what comes next, loose ends. Decisions, including rejected and deferred ideas, get an entry in `docs/decisions.md`, or an ADR when they are big; ideas not scheduled yet go to the roadmap's "On the radar".
- **Internationalization:** no user-facing text is hardcoded. UI strings go to the locale catalogs (`frontend/src/i18n/locales/`, every key in `en` and `es-MX`), API errors are codes the client translates, and formatting is locale-aware. See `docs/i18n.md`.
- **Spring first:** prefer Spring's own tools (Security, Session, Data, Validation, Scheduling) over managed services, unless the service provides something Spring can't.
- **Flyway:** until the first production deploy, migrations may be squashed into a clean baseline (ADR 0003); from then on, never edit an applied migration and add a new `V{n}__description.sql`.
- **Language of content:** sample data and seed files are in English by default; Spanish content is a per-deployment setting (e.g. the `es-MX` seed file), and Spanish domain terms get an English gloss: ice cream shops (*neverías*). See `docs/domain-model.md`.
- **Tenants:** every tenant-owned entity has `@TenantId`, and its table gets Row-Level Security policies like `V4`. Every new table's migration grants `itacatl_app` what it needs, since the app connects as that role. Code outside a request opens a `TenantContext` scope before calling a transactional service. Services still look IDs up with their business (`findByIdAndTenantId`). See `docs/tenant-isolation.md`.
- **Time:** never call `now()` directly; inject the `Clock` bean. Schedules are local times plus the business's zone ID.
- **Backend layering:** controller → service interface → implementation → repository, with DTOs at the API boundary. Keep that structure.
- **Frontend layering:** `app/` → `features/<name>/` → shared layers (`components/`, `api/`, `theme/`, `i18n/`). A feature never imports another feature; ESLint enforces it. Components use theme tokens (`bg-surface`, `rounded-card`, `text-display`), never raw colors or fonts. See `docs/architecture.md` and `docs/theming.md`.
- **Vertical-agnostic naming:** code, API and branding name things generically (`items`, `featuredItems`, `business`), never after the demo vertical (`flavors`, `scoops`).
- **Comments:** explain *why*, not *what*; match the density of the surrounding code.
- **Configuration per environment:** Spring profiles `local` (docker compose) and `aws` (prod), activated with `SPRING_PROFILES_ACTIVE`. The same image runs everywhere, so don't use Maven profiles for environment differences.
- **Logging:** SLF4J with `{}` placeholders, never `System.out`. Business events start with an emoji: 📦 data import, ⏭️ skipped record, ✅ success, 📉 out of stock, 💳 payment, 🔒 concurrency conflict, ❌ failure. Locally logs are colored text; the `aws` profile emits ECS JSON for CloudWatch.

## Working rules

- **Read-only `git` commands** (`status`, `log`, `diff`, `show`) are fine. Anything that changes the repository, and every `gh`, `aws` or `terraform` command, needs the developer's explicit confirmation: suggest the exact command instead. Commits, pushes and applies are always made by the developer.
- **This repository is public.** Never commit secrets, credentials, AWS account IDs, personal data, or real phone numbers. Use placeholders and `.env.example`-style files.
- **Cost rules are non-negotiable.** Any infrastructure change must follow the cost rules in `docs/infra-plan.md` (the target customers are small businesses). Flag anything that could create recurring AWS charges before writing it.
