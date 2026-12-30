<p align="center">
  <img src="docs/images/banner.svg" alt="itacatl: dynamic menus for small food businesses. An ice cream shop, a family eatery and a bakery publish today's menu with limited stock, each in its own theme." width="100%">
</p>

<p align="center">
  <a href="https://github.com/landoicco/itacatl/actions/workflows/ci.yml"><img src="https://github.com/landoicco/itacatl/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
</p>

**itacatl** is a marketplace where small food businesses publish **dynamic menus**: what they sell today, in a service window, with limited stock. Customers find what they want, reserve it before it sells out, and pick it up.

It is built for the way small Mexican businesses work (a *fonda*'s lunch of the day, an ice cream shop's rotating flavors, a bakery's seasonal bread), and every kind of business is configuration, not code.

> *Itacatl* is Nahuatl for the food you carry for the road, the root of the Mexican Spanish *itacate*.

## One platform, many verticals

One deployment is one marketplace for one kind of business; the demo is ice cream shops. A vertical is a theme, sample data, copy and a default language, so a new one needs no new screens ([theming guide](docs/theming.md)).

| Vertical | What its menu looks like | State |
|---|---|---|
| Ice cream shops (*neverías*) | Fixed flavors plus rotating ones, scoops in stock | ✅ Demo, `pastel` theme |
| Family eateries (*fondas*) | The *comida corrida* (set lunch) of the day | 🎨 `market` theme ready |
| Bakeries, coffee shops, *pulquerías*… | Bread of the day, seasonal specials, *curados* | 📋 Same model, a theme and a seed away |

## Status

A work in progress, built in the open.

| Milestone | State |
|---|---|
| PostgreSQL, CI, ruleset on `main`, hardened containers | ✅ Done |
| Internationalization (`en`, `es-MX`) | ✅ Done |
| Marketplace domain model and read API | ✅ Done |
| Customer UI: themes, phone and desktop layouts | ✅ Done |
| Owner and staff accounts: Spring Security, sessions in PostgreSQL | ✅ Done |
| Owner API: catalog, menu lifecycle, per-business permissions | ✅ Done |
| Owner panel: catalog and menu editor, mobile-first | ✅ Done |
| Tenant isolation: Hibernate tenant filter | ✅ Done |
| Tenant isolation: PostgreSQL Row-Level Security | ✅ Done |
| Reservations and payments ([roadmap](docs/product-spec.md#rework-roadmap)) | 📋 Planned |
| Terraform: bootstrap, modules, cost and security checks in CI (deploy-ready in `v0.3.0`, not applied yet) | ✅ Done |
| Ephemeral AWS deploy with load test and recovery evidence | 📋 Planned |

## Try it

Requires Docker with Compose v2.

```shell
cp .env.example .env
docker compose up --build
```

The backend creates its own role, `itacatl_app`, with the password in `DB_APP_PASSWORD`, then Flyway migrates with the owner's `DB_USER` and `DB_PASSWORD` ([why two roles](docs/tenant-isolation.md#two-database-roles)).

Open `http://localhost:3000`. The backend seeds three sample ice cream shops with today's and tomorrow's menus, so there is always something open or about to open. The API runs at `http://localhost:8080`:

```shell
curl -s localhost:8080/api/businesses | jq
```

The seed also creates two demo accounts, `ana@example.com` (owner of two shops) and `luis@example.com` (owner of one, staff in another), both with the password `itacatl-demo`. Sign in with **For businesses** in the header to open the owner panel: build tomorrow's menu from the catalog, publish it, and see it on the marketplace. Luis sees Sunny Scoops read-only, as staff.

The database has no persistent volume, so data resets with `docker compose down`.

## Product

```mermaid
flowchart LR
    find[Find<br/>menus open now or soon] --> reserve[Reserve<br/>stock is held]
    reserve --> pay[Pay<br/>cash or bank transfer]
    pay --> pickup[Pick up<br/>or eat on site]
```

What makes it different from a generic store is that menus are **dynamic**: they belong to a service window and run out. Businesses keep a catalog of what they know how to make and publish a menu per service, with that day's price and stock ([domain model](docs/domain-model.md)).

## Built for translation

The codebase is in English; the first deployment serves Mexican users in Spanish. Internationalization is a design rule, not an afterthought:

- No hardcoded UI text: every string lives in a per-locale catalog, type-checked against English, and CI fails when a translation is missing.
- The API returns stable error codes ([RFC 9457 Problem Details](docs/domain-model.md#errors)) and local dates as data, so the client words them in the user's language.
- Prices, dates and times go through `Intl`, in each business's own time zone.
- Language, theme and sample data are chosen per deployment.

How it works: [i18n guide](docs/i18n.md).

## Architecture

### Local

Compose runs the same images that would run in AWS. nginx plays the role CloudFront has in production: it serves the frontend build and forwards `/api` on the same origin.

```mermaid
flowchart LR
    browser([Browser]) -->|":3000"| nginx
    subgraph compose [Docker Compose]
        nginx["frontend<br/>nginx + React build"] -->|/api| backend["backend<br/>Spring Boot"]
        backend --> db[("PostgreSQL 18")]
    end
```

### AWS (ready, not deployed)

A single low-cost production environment, deploy-ready but kept off: validated on every PR, never applied to an account yet, and applied only to capture evidence. Notifications (SQS, Lambda, WhatsApp) wait for reservations ([infra plan](docs/infra-plan.md#terraform-layout)). Estimated at ~$25/month if left running (at most $29.80 in the worst month, checked in CI), under a hard ceiling of $30. Design in [ADR 0002](docs/adr/0002-low-cost-production-architecture.md).

```mermaid
flowchart LR
    user([Browser]) --> cf[CloudFront]
    cf -->|"/*"| s3[("S3<br/>frontend build")]
    cf -->|"/api/*"| ec2
    subgraph vpc [VPC, no NAT]
        ec2["EC2 spot<br/>ASG min = max = 1"] --> rds[("RDS PostgreSQL<br/>single-AZ")]
    end
```

Layers, patterns and the rules that keep them: [architecture guide](docs/architecture.md).

## Engineering highlights

**Backend**
- **Tenant isolation in layers:** Hibernate's `@TenantId` adds the request's business to every query and insert, failing closed when no business is set. Below it, PostgreSQL Row-Level Security applies the same rule to every statement, native SQL included: the app connects as a role that owns nothing and cannot bypass the policies, and the public marketplace can only read published menus. Composite foreign keys `(id, tenant_id)` reject any row that mixes two businesses ([tenant isolation](docs/tenant-isolation.md)).
- **Deterministic time:** schedules are local times plus a zone ID, and "now" comes from an injected `Clock`, so opening hours are tested at a frozen moment.
- **No N+1:** the shop list loads every shop's hours and next menu in a fixed number of queries.
- **Real database in tests:** integration tests run against PostgreSQL in Testcontainers, which also validates every Flyway migration.
- **Sessions that survive the server:** Spring Security with sessions stored in PostgreSQL by Spring Session, so a replaced spot instance signs nobody out. CSRF tokens, session fixation protection and one error for every failed sign-in, so emails cannot be enumerated ([security guide](docs/security.md)).
- **Authorization in three layers:** URL rules require a session, `@PreAuthorize` on the services checks the user's role in that business, and every lookup is scoped to the business, so a foreign ID is a 404.
- **Errors a form can use:** field errors carry their constraint as a code, and business rules answer 422 with their own code, all as Problem Details the client translates.

**Frontend**
- **Themes as design tokens:** components only use semantic utilities (`bg-surface`, `rounded-card`), so a vertical's identity is a block of CSS variables ([theming](docs/theming.md)).
- **Enforced architecture:** package-by-feature, with ESLint failing CI if one feature imports another.
- **Server state done right:** TanStack Query for API data, a typed client that turns Problem Details into translated error codes.
- **Tests through the network:** pages are tested on the real routes with the API faked by MSW, and the clock frozen.
- **An owner panel built for the phone:** edits save as they happen, quick taps are sent in order, a session that ends sends the owner to sign in from any screen, and form errors come from the backend's validation ([owner panel](docs/owner-panel.md)).

**Delivery**
- **One image, every environment:** Spring profiles change configuration only; the `aws` profile logs ECS JSON for CloudWatch.
- **Guarded `main`:** CI (format, lint, tests, Terraform checks and cost ceiling, image builds) is required by a ruleset; actions are pinned to commit SHAs, and Dependabot sends grouped weekly updates ([CI and safeguards](docs/ci.md)).
- **Reproducible toolchain:** JDK, Maven, Node and Terraform are pinned in a Nix flake, and CI runs in the same flake's shells; Terraform is HashiCorp's own binary, checked against its published SHA-256.
- **Infrastructure tested without a cloud account:** Terraform's tests run against a mocked AWS provider, so the infrastructure is checked on every change and deployed only on purpose ([Terraform guide](docs/terraform.md)).

## Stack

- **Backend:** Java 21, Spring Boot 4, Spring Security, Spring Session JDBC, Spring Data JPA, Flyway, Maven
- **Frontend:** React 19, TypeScript, Vite, Tailwind CSS 4, React Router, TanStack Query, i18next
- **Tests:** JUnit 6, Testcontainers, Vitest, Testing Library, MSW
- **Database:** PostgreSQL 18
- **Infrastructure:** Docker Compose locally; AWS with Terraform, ready to deploy (not applied yet)

## API

The marketplace is public and read-only; dates and times are local to each business. Details in the [domain model](docs/domain-model.md#public-read-api).

| Method | Path | Description |
|---|---|---|
| `GET` | `/api/businesses` | Every business with its opening status and the items of its next menu |
| `GET` | `/api/businesses/{slug}` | Profile, weekly hours and upcoming menus |
| `GET` | `/api/menus/{id}` | A published menu with its items, prices and availability |

Accounts sign in with a session cookie; `POST`, `PUT` and `DELETE` requests need the CSRF token. Details in the [security guide](docs/security.md).

| Method | Path | Description |
|---|---|---|
| `POST` | `/api/auth/login` | Signs in with email and password; returns the user and their businesses |
| `POST` | `/api/auth/logout` | Ends the session |
| `GET` | `/api/auth/me` | The signed-in user and their businesses, or 401 |

The management API, under `/api/manage/businesses/{slug}`, is for members of that business: owners change, staff read. Full list and rules in the [domain model](docs/domain-model.md#management-api).

| Method | Path | Description |
|---|---|---|
| `GET` `POST` | `/items` | The catalog, archived items included; create an item |
| `PUT` | `/items/{itemId}` | Edit an item; `POST …/archive` and `…/unarchive` hide or restore it |
| `GET` `POST` | `/menus` | Menus with drafts; create a draft for a date and window |
| `PUT` `DELETE` | `/menus/{menuId}` | Reschedule or delete a draft |
| `POST` | `/menus/{menuId}/duplicate`, `/publish` | Copy a menu into a new draft; show it to customers |
| `POST` `PUT` `DELETE` | `/menus/{menuId}/items…` | Offer a catalog item, set that day's price and stock, remove it |

## Development

The toolchain (JDK, Maven, Node, Terraform) is pinned in `flake.nix`. Run `nix develop` to enter it.

AI assistants are optional and not part of the toolchain. Those that read [`AGENTS.md`](AGENTS.md) get the project's conventions and working rules; `CLAUDE.md` imports it for Claude Code.

```shell
# backend/
mvn verify          # format check, build, unit and integration tests
mvn spotless:apply  # format Java and pom.xml

# frontend/
npm ci
npm run dev         # with the backend on :8080; add ?theme=market to try another theme
npm run lint && npm test -- --run && npm run build
```

Every pull request updates the documentation it affects, so `main` and its docs stay consistent.

## Releases

Versions follow [Semantic Versioning](https://semver.org), with one version for the whole repository: the backend and the frontend ship together, so `backend/pom.xml` and `frontend/package.json` always carry the same number.

- **`0.y.z` until the first production deploy.** Each minor version closes a milestone, from the [rework roadmap](docs/product-spec.md#rework-roadmap) or the [infra plan](docs/infra-plan.md#work-phases): `0.1.0` the marketplace and the owner panel, `0.2.0` tenant isolation with Hibernate and Row-Level Security, `0.3.0` the infrastructure ready to deploy with Terraform ([D-006](docs/decisions.md#d-006--2026-12-29--the-next-release-is-v030-deploy-ready-infrastructure-on-the-current-product)). While the schema can still be squashed into a clean baseline ([ADR 0003](docs/adr/0003-squash-migrations-before-first-deploy.md)), a new version may need a fresh database.
- **`1.0.0` with the first production deploy.** From then on, migrations are never edited and an upgrade keeps the data.
- **Cutting a release:** the pull request that completes a milestone sets the new version in both files. Once it is merged, `main` gets an annotated tag and a GitHub Release. Its notes are written by hand in `release-desc-body.md` (git-ignored), summarizing what the milestone delivers rather than listing pull requests:

```shell
git tag -a v0.1.0 -m "Marketplace and owner panel"
git push origin v0.1.0
gh release create v0.1.0 --title "v0.1.0" --notes-file release-desc-body.md
```

## Documentation

| Document | Contents |
|---|---|
| [Roadmap](docs/roadmap.md) | Where the work stands, what comes next, loose ends, ideas on the radar |
| [Decisions](docs/decisions.md) | Smaller decisions, including rejected and deferred ideas |
| [Product spec](docs/product-spec.md) | Scope, domain rules, order flow, rework roadmap |
| [Domain model](docs/domain-model.md) | Tables, tenant integrity, time handling, read and management API, errors, sample data |
| [Architecture](docs/architecture.md) | Backend and frontend layers, patterns, enforced dependency rules, tests |
| [Security](docs/security.md) | Spring Security, sign-in, per-business permissions, sessions in PostgreSQL, CSRF |
| [Tenant isolation](docs/tenant-isolation.md) | How businesses' data is kept apart: Hibernate `@TenantId`, tenant scopes, PostgreSQL Row-Level Security and its two roles, which tenant each caller runs as, traps |
| [Owner panel](docs/owner-panel.md) | The panel's screens, API layer, session handling, cache updates, forms and their decisions |
| [Theming](docs/theming.md) | Design tokens, themes and how to add a vertical |
| [i18n guide](docs/i18n.md) | How translations are wired in, dates and times, safety nets |
| [CI and safeguards](docs/ci.md) | CI jobs, the ruleset on `main`, Dependabot and runtime upgrades |
| [Infra plan](docs/infra-plan.md) | AWS architecture, cost rules, work phases |
| [Terraform](docs/terraform.md) | Stacks, remote state, checks and tests without AWS, first-deploy runbook |
| [The `aws` profile](docs/aws-profile.md) | How the backend runs in AWS: secrets from Secrets Manager, IAM sign-in to RDS, verified TLS |
| [ADRs](docs/adr/README.md) | Architecture decisions and their trade-offs |

## Layout

```
backend/    Spring Boot API
frontend/   React app
infra/      Terraform for AWS (not deployed)
nix/        packages the dev shell defines itself
docs/       guides, product spec, infra plan, ADRs (docs/adr/)
```

## License

[MIT](LICENSE)
