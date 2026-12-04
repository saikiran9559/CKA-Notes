#!/usr/bin/env bash
# Scenario 01 solution.
# Diagnosis: k describe svc web-svc -n shop    -> Endpoints: <none>
#            k get po -n shop --show-labels    -> pods carry app=web
#            selector says app=webb            -> FAULT 1
#            after fixing: endpoints appear but curl still dead ->
#            targetPort 8080 vs containerPort 80 -> FAULT 2
set -euo pipefail

kubectl patch svc web-svc -n shop --type=json -p '[
  {"op":"replace","path":"/spec/selector/app","value":"web"},
  {"op":"replace","path":"/spec/ports/0/targetPort","value":80}
]'

sleep 2
kubectl exec client -n shop -- curl -s --max-time 2 http://web-svc | head -4
echo "done; run: bash lab.sh verify"
