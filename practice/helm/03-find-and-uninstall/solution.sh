#!/usr/bin/env bash
# Scenario 03 solution.
# The one-flag lesson: helm list is NAMESPACED, so a release whose
# namespace you do not know is found with -A, same reflex as
# kubectl get -A.
set -euo pipefail

helm list -A                                     # NAMESPACE column answers task 1

echo "ops-archive" > /root/release-ns.txt

helm uninstall legacy -n ops-archive             # task 2; the ns itself stays,
                                                 # uninstall only removes the
                                                 # release's resources

helm list -A                                     # keep-me alone remains
echo "done; run: bash lab.sh verify"
