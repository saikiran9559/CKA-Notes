#!/usr/bin/env bash
# Drill 3-4 solution.
# resourceNames facts that decide exam points:
#   - works with get/update/patch/delete: verbs that TARGET a name
#   - can NOT restrict list/watch/create (no name at request time);
#     granting list "for convenience" leaks every secret's existence,
#     which is exactly what least-privilege questions test
#   - can-i must be asked with the NAMED form (secret/report-token);
#     the unnamed form answers for all names and correctly says no
set -euo pipefail

kubectl create role token-reader -n vault \
  --verb=get --resource=secrets --resource-name=report-token

kubectl create rolebinding token-reader-binding -n vault \
  --role=token-reader --serviceaccount=vault:reporter

AS="--as=system:serviceaccount:vault:reporter"
kubectl auth can-i get secret/report-token -n vault $AS | tee /root/r3-4-allowed.txt
kubectl auth can-i get secret/db-root-pass -n vault $AS | tee /root/r3-4-denied.txt || true
kubectl auth can-i list secrets -n vault $AS || true   # expect: no

echo "done; run: bash lab.sh verify"
