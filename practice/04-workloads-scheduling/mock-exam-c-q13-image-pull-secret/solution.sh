#!/usr/bin/env bash
# Q13 solution.
# Wiring levels for pull credentials, weakest to strongest reach:
#   per-pod:  spec.imagePullSecrets (explicit, repetitive)
#   per-SA:   sa.imagePullSecrets   (every NEW pod using that SA
#             inherits it at admission; this is what the task wants)
# The inherited secret appears in pod.spec.imagePullSecrets even
# though the deployment template never mentions it; that admission
# copy is the proof the verifier looks for.
set -euo pipefail

kubectl -n project-registry create secret docker-registry regcred \
  --docker-server=registry.example.com \
  --docker-username=ci-bot \
  --docker-password=S3cr3t-CI-2026 \
  --docker-email=ci@example.com

kubectl -n project-registry patch sa default \
  -p '{"imagePullSecrets":[{"name":"regcred"}]}'

# create AFTER the SA patch so the first pods already inherit
kubectl -n project-registry create deployment private-app \
  --image=registry.example.com/team/app:1.0 --replicas=1

sleep 5
kubectl -n project-registry get pods
POD=$(kubectl -n project-registry get pods -l app=private-app -o jsonpath='{.items[0].metadata.name}')
echo "inherited pull secrets on the pod:"
kubectl -n project-registry get pod "$POD" -o jsonpath='{.spec.imagePullSecrets}{"\n"}'
echo "(ErrImagePull is expected; the registry does not exist)"
echo "done; run: bash lab.sh verify"
