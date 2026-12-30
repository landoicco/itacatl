#!/usr/bin/env bash
# Fails when a stack or module declares a resource type that resource-types.txt does not list, so
# no billable resource joins the stacks without being priced. Run from the repository root.
set -euo pipefail

cd "$(dirname "$0")"

declared=$(grep -rhoE '^resource "[a-z0-9_]+"' --include='*.tf' --exclude-dir=.terraform . |
  cut -d'"' -f2 | sort -u)
listed=$(grep -vE '^\s*(#|$)' resource-types.txt | awk '{print $1}' | sort -u)

unlisted=$(comm -23 <(echo "$declared") <(echo "$listed"))
if [[ -n "$unlisted" ]]; then
  echo "Resource types missing from infra/resource-types.txt; price them or show they are free:"
  echo "$unlisted"
  exit 1
fi

# A type nobody uses any more is dropped too, so the list stays a true picture of the stacks.
stale=$(comm -13 <(echo "$declared") <(echo "$listed"))
if [[ -n "$stale" ]]; then
  echo "Resource types listed in infra/resource-types.txt that no stack declares; remove them:"
  echo "$stale"
  exit 1
fi

echo "Every resource type is priced in infra/resource-types.txt."
