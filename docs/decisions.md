# Decisions

Big technical decisions live as ADRs in [docs/adr/](adr/README.md).

### D-001 · 2026-11-26 · Docker images build from their Dockerfiles, not from Nix
- **Status:** Accepted
- **Context:** the dev toolchain moved to a Nix flake, and Nix can also build container images.
- **Decision:** keep building the backend and frontend images from their Dockerfiles.
- **Why:** trying the app locally needs only Docker, with no Nix installed.

### D-002 · 2026-11-27 · Edge protection through CloudFront's free flat-rate plan
- **Status:** Deferred
- **Context:** sign-in rate limiting runs in Spring ([security](security.md#sign-in-rate-limiting)), so limited requests still reach the instance.
- **Decision:** move to CloudFront's free flat-rate plan, which includes WAF with IP rate limiting and caps the bill.
- **Why:** not needed before real traffic, and two things are unconfirmed: whether Terraform can manage the plan, and whether it allows a custom origin header ([ADR 0006](adr/0006-origin-secret-header.md)).
- **Revisit when:** the app is launched and sign-in abuse shows up on the instance.

### D-003 · 2026-11-27 · TLS on the hop from CloudFront to the backend
- **Status:** Deferred
- **Context:** CloudFront reaches the backend over plain HTTP, protected only by the secret origin header ([ADR 0006](adr/0006-origin-secret-header.md)).
- **Decision:** add a certificate for an origin name, kept across spot replacements.
- **Why:** a certificate needs a domain, and the domain is an optional deployment setting.
- **Revisit when:** a deployment has its own domain.

### D-004 · 2026-12-20 · State docs follow the handoff formats
- **Status:** Accepted
- **Context:** the project's state lived in `docs/status.md`, a format of its own, and dropped ideas were not recorded.
- **Decision:** `docs/roadmap.md` for the state, `docs/decisions.md` for smaller decisions, including rejected and deferred ideas, and ADRs with an index, all in fixed formats.
- **Why:** the same layout in every repo lets an assistant or a contributor resume from the docs alone, and a recorded rejection stops the same idea from being proposed again.

### D-005 · 2026-12-20 · Catalog mode for physical stores
- **Status:** Deferred
- **Context:** a hardware or stationery store has a standing catalog, not a dated menu.
- **Decision:** a second offer mode, chosen per vertical next to dynamic menus: stock on the item, customers order ahead and pay at pickup; large catalogs need search, categories, pagination and bulk import.
- **Why:** the core flow for dynamic menus comes first; slice 4 must not tie orders to dated menus so tightly that this needs a rewrite.
- **Revisit when:** dynamic menus and reservations are done, or a store vertical is chosen.
