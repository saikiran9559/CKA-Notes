#!/usr/bin/env bash
# Drill 3-5 solution.
# The mental model: a Service is ONLY a stable name + VIP. WHO stands
# behind it normally comes from the selector -> endpoint controller.
# Drop the selector and that controller does nothing; you own the
# backend list via an EndpointSlice whose kubernetes.io/service-name
# label points at the Service. kube-proxy treats hand-made slices
# exactly like generated ones (but skips endpoints without
# conditions.ready: true).
# This is the docs' recipe for pointing a cluster name at databases
# or systems that live outside selector reach, without ExternalName.
set -euo pipefail

PG_IP=$(kubectl get pod pg -n legacy -o jsonpath='{.status.podIP}')
echo "legacy pod IP: $PG_IP"

kubectl apply -f - <<EOF
apiVersion: v1
kind: Service
metadata:
  name: db
  namespace: shop
spec:                      # no selector on purpose
  ports:
  - port: 80
    targetPort: 80
---
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: db-1
  namespace: shop
  labels:
    kubernetes.io/service-name: db     # the ONLY link to the Service
addressType: IPv4
ports:
- name: ""
  protocol: TCP
  port: 80
endpoints:
- addresses:
  - "${PG_IP}"
  conditions:
    ready: true                        # kube-proxy skips non-ready
EOF

kubectl get endpointslices -n shop
kubectl exec -n shop tester -- wget -qO- -T 3 http://db.shop.svc.cluster.local | head -2
echo "done; run: bash lab.sh verify"
