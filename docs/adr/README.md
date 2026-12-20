# Architecture decision records

| ADR | Decision | Status |
|---|---|---|
| [0001](0001-rewrite-migrations-for-postgresql.md) | Rewrite the existing Flyway migrations for PostgreSQL | Accepted |
| [0002](0002-low-cost-production-architecture.md) | Low-cost production architecture | Accepted |
| [0003](0003-squash-migrations-before-first-deploy.md) | Squash migrations until the first production deploy | Accepted |
| [0004](0004-server-side-sessions-instead-of-jwt.md) | Server-side sessions in PostgreSQL instead of JWT | Accepted |
| [0005](0005-shared-schema-tenant-isolation.md) | One shared schema, isolated by Hibernate and Row-Level Security | Accepted |
| [0006](0006-origin-secret-header.md) | A secret origin header between CloudFront and the backend, without TLS | Accepted |
