#!/usr/bin/env bash
# Scenario 01 solution: the complete opening sequence of every
# exam helm question: add -> update -> search -> install.
set -euo pipefail

helm repo add podinfo https://stefanprodan.github.io/podinfo
helm repo update                                    # like apt update: refresh the index

helm search repo podinfo --versions | head -5       # task 2: version listing lives HERE
                                                    # (search hub = all of ArtifactHub,
                                                    #  search repo = only what YOU added)

helm install web podinfo/podinfo \
  --version 6.5.4 \
  -n helmdrill --create-namespace \
  --set replicaCount=2 \
  --wait --timeout 2m
# --version picks the CHART version from the search output.
# --set lands in the release's values; kubectl scale would change the
# deployment but NOT the recorded values, and the next helm upgrade
# would silently revert it. That is why the grader reads helm get values.

helm list -n helmdrill
helm get values web -n helmdrill
echo "done; run: bash lab.sh verify"
