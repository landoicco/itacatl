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

### D-006 · 2026-12-29 · The next release is v0.3.0: deploy-ready infrastructure on the current product
- **Status:** Accepted
- **Context:** the app has slices 1a to 3b (browsing menus and the owner panel, isolated per business), and the infrastructure is close to [deploy-ready](infra-plan.md#deploy-ready). Nothing defined what the next release needs.
- **Decision:** `v0.3.0` is released when the infrastructure meets the deploy-ready definition, on top of the product as it is: Infracost in CI, the backend image built for arm64 in CI, and a runbook that goes end to end. No product slice is required; reservations, customer identity by WhatsApp and bank transfers (slices 4 to 6) come in later versions. `1.0.0` stays tied to the first production deploy.
- **Why:** a release that can be deployed by following the runbook is worth having before the product grows, and the slices that add external services and recurring costs (WhatsApp, notifications) are easier to add on a released base. Staying on `0.y.z` until the deploy lets slice 4 still squash its migrations into the baseline ([ADR 0003](adr/0003-squash-migrations-before-first-deploy.md)).

### D-007 · 2026-12-29 · CI cross-builds the arm64 backend image as the runbook does
- **Status:** Accepted
- **Context:** the backend runs on Graviton (arm64), and CI only built the image for x86.
- **Decision:** the `Docker images` job registers QEMU with `tonistiigi/binfmt` and runs the runbook's `docker buildx build --platform linux/arm64`, on the same x86 runner.
- **Why:** it checks the deploy path itself, the cross-build from an x86 machine, and only the final stage runs under emulation, so the build stays fast. The `binfmt` image runs privileged, so it is pinned by digest like the actions are by SHA; Dependabot does not update an image named in a `run:` step, so a new digest is taken by hand (`docker buildx imagetools inspect tonistiigi/binfmt`) when emulation needs a newer QEMU.
- **Rejected:** GitHub's native arm64 runner, faster but it skips the cross-build the maintainer runs; `docker/setup-qemu-action` and `setup-buildx-action`, two more dependencies that pull the same `binfmt` image.

### D-008 · 2026-12-29 · The cost ceiling is checked offline, not by Infracost
- **Status:** Accepted
- **Context:** the deploy-ready definition ([D-006](#d-006--2026-12-29--the-next-release-is-v030-deploy-ready-infrastructure-on-the-current-product)) asked for an Infracost estimate within the $30 ceiling in CI, which needs an account at Infracost for its pricing API.
- **Decision:** bound every source of cost in the code instead. `infra/resource-types.txt` lists each resource type the stacks may declare as fixed, usage or free, and CI fails on a type it does not list. `envs/prod/tests/cost.tftest.hcl` prices prod's worst month (the values prod sets in its locals, AWS's prices committed in the test) and fails above $30. Compute is bounded by a maximum spot price of $0.0125/hour, since AWS otherwise caps spot at the on-demand price, which would allow about $47/month.
- **Why:** no account at a third party, and the check gives certainty for the fixed part of the bill, where Infracost only multiplied usage assumptions. A rule that tests enforce is also easier to defend than a report. What it cannot bound is listed with the [estimate](infra-plan.md#estimated-monthly-cost-if-left-running).
- **Rejected:** Infracost, needs an account; a self-hosted pricing API, still needs the key to download prices; tools that read a `terraform plan`, which needs AWS credentials; the AWS Price List API, the same.

### D-009 · 2026-12-29 · A budget action that stops prod at the ceiling
- **Status:** Deferred
- **Context:** AWS Budgets, an account prerequisite, only emails; usage costs are not bounded in code ([D-008](#d-008--2026-12-29--the-cost-ceiling-is-checked-offline-not-by-infracost)).
- **Decision:** a budget action that stops the instance and the database when the month's cost reaches the ceiling.
- **Why:** a true hard cap, but it takes the marketplace down, and nothing has run in AWS yet to show it is needed.
- **Revisit when:** the app is launched and usage costs approach the ceiling.

### D-010 · 2026-12-30 · Demo deploys load sample data through Parameter Store
- **Status:** Accepted
- **Context:** the runbook's smoke test opens a shop and signs in to the owner panel, but prod starts with an empty database: the seed is off by default, and only the `local` profile sets the demo password. The deploy-ready definition ([D-006](#d-006--2026-12-29--the-next-release-is-v030-deploy-ready-infrastructure-on-the-current-product)) needs that runbook to go end to end.
- **Decision:** an optional `seed_file` in prod's `terraform.tfvars`. With it, the `backend` module writes the seed's settings under the app's Parameter Store path, with a random demo password as a SecureString that the `demo_password` output gives back. Without it, the default, no parameter exists and prod starts empty.
- **Why:** it reuses the seeder as it is, which loads an empty database only and requires a password, and the path the `aws` profile already imports, so neither Java nor IAM changes. Standard parameters cost nothing. The demo accounts are reachable from the internet, so their password is random and lives only in the encrypted state and Parameter Store, never in git.
- **Rejected:** `aws ssm put-parameter` by hand in the runbook, outside the state, so a destroy leaves the parameters behind and nothing tests them; a smoke test without data, which leaves sign-in and cookies through CloudFront unchecked; a command to create an owner, product work ahead of its slice.
