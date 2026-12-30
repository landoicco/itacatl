# Roadmap

Where the work stands and what comes next. Product slices are detailed in the [rework roadmap](product-spec.md#rework-roadmap), infrastructure phases in the [infra plan](infra-plan.md#work-phases), and the reasons behind choices in [decisions](decisions.md) and the [ADRs](adr/README.md).

## Now
_Updated 2026-12-30_
- **Branch:** `infra/prod-seed` (PR #71): optional sample data for demo deploys, so the runbook's smoke test can sign in; the one gap found walking the [deploy-ready](infra-plan.md#deploy-ready) checklist before release `v0.3.0`.
- **Checklist:** items 1, 2, 3 and 5 already met; item 4, the end-to-end runbook, is met with this PR.
- **Done:** `seed_file` in prod's `terraform.tfvars`, off by default, writes the seed's settings to Parameter Store with a random demo password, the `demo_password` output ([D-010](decisions.md#d-010--2026-12-30--demo-deploys-load-sample-data-through-parameter-store)); runbook steps 5 and 8; docs-gardener and code review fixes applied. No cost, no Java change.
- **Infrastructure:** ready but off; nothing is created in AWS until the maintainer launches, under a hard $30/month ceiling ([cost rules](infra-plan.md#cost-rules)).
- **In progress / uncommitted:** nothing; the PR is ready to merge once this handoff is pushed and CI is green.
- **Next:** merge #71; then the `v0.3.0` release PR (Next, item 1).
- **Open questions:** none.

## Next
1. Release `v0.3.0`: version bump in `pom.xml` and `package.json`, tag and GitHub Release ([D-006](decisions.md#d-006--2026-12-29--the-next-release-is-v030-deploy-ready-infrastructure-on-the-current-product)).
2. Slice 4, cash reservations.
3. Slice 5, customer identity.
4. Slice 6, bank transfers and notifications, with the `notifications` Terraform module.

## Loose ends
- A 409 response for optimistic locking conflicts: slice 4, with the stock holds.
- A public write, such as a reservation, gets the `NONE` tenant scope until it is given one on purpose ([tenant isolation](tenant-isolation.md#the-interceptor-and-the-url-rules)): slice 4.
- The owner panel's menu list has no upper bound or history ("see past menus"): when menus pile up.
- Creating a catalog item from the menu editor: owner panel polish.
- The slug is resolved more than once per management request ([tenant isolation](tenant-isolation.md#known-limitations)): only if it shows up in profiling.

## On the radar
- Catalog mode for physical stores, a second offer mode per vertical ([D-005](decisions.md#d-005--2026-12-20--catalog-mode-for-physical-stores)).
- Package-by-module backend with Spring Modulith.
- An optional color per item, for the UI.
- Per-vertical copy in the locale catalogs ([i18n](i18n.md#known-limitations)).
- A flow video in the README, once more screens exist.
- More observability once real traffic exists, within CloudWatch's free metrics and alarms: an `ERROR` log metric filter, a `CPUSurplusCreditsCharged` alarm, a few Micrometer metrics, Database Insights Standard ([observability module](../infra/modules/observability/README.md)).
- Edge protection through CloudFront's free flat-rate plan ([D-002](decisions.md#d-002--2026-11-27--edge-protection-through-cloudfronts-free-flat-rate-plan)).
- Sample menus that follow the calendar on a long-running demo deploy: the seed dates them from its one run into an empty database ([D-010](decisions.md#d-010--2026-12-30--demo-deploys-load-sample-data-through-parameter-store)).
- TLS on the hop from CloudFront to the backend ([D-003](decisions.md#d-003--2026-11-27--tls-on-the-hop-from-cloudfront-to-the-backend)).

## Done
- 2026-12-29 · #70: cost ceiling checked offline: worst-month test, resource type allowlist, spot price cap (D-008); budget action deferred (D-009).
- 2026-12-29 · #69: backend image cross-built for arm64 in CI, `binfmt` pinned by digest (D-007).
- 2026-12-29 · #68: release `v0.3.0` defined (D-006), runbook closed with account prerequisites and first-apply checks.
- 2026-12-20 · #67: state docs and ADRs moved to the handoff formats, whole-repo docs review.
- 2026-11-27 · #64: secret origin header and sign-in rate limiting.
- 2026-11-27 · #63: `observability` module: CloudWatch alarms and a dashboard.
- 2026-11-27 · #62: `frontend` module: S3 and CloudFront, optional domain.
- 2026-11-27 · #60: `backend` module: spot instance, IAM sign-in to RDS, Trivy in CI.
- 2026-11-27 · #59: `database` module.
- 2026-11-27 · #58: `network` module and the `envs/prod` stack.
- 2026-11-26 · #55: CI runs inside the Nix flake's toolchain.
- 2026-11-15 · #53: Terraform bootstrap (Phase 1).
- 2026-11-15 · #52: `AGENTS.md` and the project docs.
- 2026-10-31 · v0.2.0 (#45): tenant isolation released.
- 2026-10-31 · #44: slice 3b, Row-Level Security.
- 2026-10-31 · #43: slice 3a, tenant filter.
- 2026-10-24 · #40: slice 2c, owner panel.
- 2026-10-24 · #37: slice 2b, owner API.
- 2026-10-17 · #36: slice 2a, owner and staff accounts.
- 2026-10-17 · #35: legacy product catalog removed.
- 2026-10-17 · #34: slice 1b, customer UI and redesign.
- 2026-10-17 · #33: slice 1a, domain model and read API.
