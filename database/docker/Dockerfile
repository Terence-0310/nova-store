# Nova development/test PostgreSQL image.
# Base: official PostgreSQL 18 (Debian trixie). Exact tag pinned below; never use "latest".
# Adds pgTAP + pg_prove so the automated database test suite can run inside the container.
# Production should use the plain official image (pgTAP is only installed into the test database).
# Tag kept literal (no ARG) so Dependabot can track it; major upgrades are ignored (pg_upgrade needed).
FROM postgres:18.7-trixie

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      postgresql-18-pgtap=1.3.4-2.pgdg13+1 \
      libtap-parser-sourcehandler-pgtap-perl=3.37-1.pgdg130+1 \
 && rm -rf /var/lib/apt/lists/*
