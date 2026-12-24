#!/usr/bin/env bash
# Drill 2-6 solution.
# Diagnosis path:
#   curl -H 'Host: app.example.com' http://localhost:30080/  -> 404
#     (the LISTENER answers, so the gateway is alive; 404 = no route
#      matched, which for a "correct" route means NOT ATTACHED)
#   kubectl describe httproute web -n web-app
#     -> Accepted: False, reason: NotAllowedByListeners
#   kubectl get gateway shared -n infra -o yaml
#     -> listener allowedRoutes.namespaces.from: Same
# The gateway decides WHO may attach; the route cannot force itself
# in. Fix on the GATEWAY side + consent label on the namespace.
# Mirror rule vs drill 11:
#   route -> gateway crossing: listener allowedRoutes (gateway's knob)
#   route -> backend crossing: ReferenceGrant (target namespace's knob)
set -euo pipefail

kubectl patch gateway shared -n infra --type=json -p '[
  {"op":"replace","path":"/spec/listeners/0/allowedRoutes","value":
    {"namespaces":{"from":"Selector","selector":{"matchLabels":{"gateway-access":"granted"}}}}}]'

kubectl label namespace web-app gateway-access=granted --overwrite

echo "waiting for the controller to adopt the route..."
for _ in $(seq 1 10); do
  ACC=$(kubectl get httproute web -n web-app \
    -o jsonpath='{.status.parents[0].conditions[?(@.type=="Accepted")].status}' 2>/dev/null)
  [ "$ACC" = "True" ] && break
  sleep 2
done
kubectl get httproute web -n web-app \
  -o jsonpath='Accepted: {.status.parents[0].conditions[?(@.type=="Accepted")].status}{"\n"}'

curl -s -o /dev/null -w 'gateway answers: %{http_code}\n' --max-time 5 \
  -H 'Host: app.example.com' http://localhost:30080/
echo "done; run: bash lab.sh verify"
