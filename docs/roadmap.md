# Roadmap

Where the work stands and what comes next. Product slices are detailed in the [rework roadmap](product-spec.md#rework-roadmap), infrastructure phases in the [infra plan](infra-plan.md#work-phases), and the reasons behind choices in [decisions](decisions.md) and the [ADRs](adr/README.md).

## Now
_Updated 2026-12-20_
- **Branch:** `docs/handoff-format`: move the state docs and the ADRs to the handoff formats ([D-004](decisions.md#d-004--2026-12-20--state-docs-follow-the-handoff-formats)), and apply a whole-repo docs review.
- **Done:** on this branch, `docs/status.md` split into this page and [decisions](decisions.md), ADRs reformatted with an [index](adr/README.md), outdated docs and comments fixed, `/code-review high` findings applied (catalog mode recorded as [D-005](decisions.md#d-005--2026-12-20--catalog-mode-for-physical-stores)). Before it: [v0.2.0](https://github.com/landoicco/itacatl/releases) (tenant isolation), infra Phase 1 and Phase 2 except `notifications` and the runbook's last step, and #64 (origin header, sign-in rate limiting).
- **Infrastructure:** ready but off; nothing is created in AWS until the maintainer launches, under a hard $30/month ceiling ([cost rules](infra-plan.md#cost-rules)).
- **In progress / uncommitted:** nothing; the branch is pushed, the PR is not opened yet.
- **Next:** open the PR and merge it; then Phase 3 of the infra plan: Infracost and the arm64 image build in CI.
- **Open questions:** none.

## Next
1. Phase 3: Infracost and the arm64 image build in CI ([infra plan](infra-plan.md#phase-3-ci)).
2. Close the runbook: every module's first-apply checks in one place, and the account prerequisites created by hand (hosted zone, AWS Budgets, the maintainer's sign-in).
3. Slice 4, cash reservations; it may go before the infra items if the maintainer prefers.
4. Slice 5, customer identity.
5. Slice 6, bank transfers and notifications, with the `notifications` Terraform module.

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
- TLS on the hop from CloudFront to the backend ([D-003](decisions.md#d-003--2026-11-27--tls-on-the-hop-from-cloudfront-to-the-backend)).

## Done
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
