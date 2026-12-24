#!/usr/bin/env bash
# Drill 2-4 solution.
# Mental model: an aggregated ClusterRole is a LABEL QUERY over other
# ClusterRoles. The parent declares the query (aggregationRule); the
# controller keeps parent.rules = union of every matching role's
# rules. Consequences worth remembering:
#   - whatever you write into the parent's `rules` is overwritten
#   - granting MORE later = create another labeled role; the parent
#     and the binding never change (that is the whole point)
#   - built-ins work the same way: view/edit/admin aggregate too
set -euo pipefail

kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitor-core
  labels:
    rbac.example.com/aggregate-to-monitor: "true"
rules:
- apiGroups: [""]
  resources: ["pods", "services"]
  verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitor-nodes
  labels:
    rbac.example.com/aggregate-to-monitor: "true"
rules:
- apiGroups: [""]
  resources: ["nodes"]
  verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitor-all
aggregationRule:
  clusterRoleSelectors:
  - matchLabels:
      rbac.example.com/aggregate-to-monitor: "true"
rules: []        # placeholder; the controller overwrites this
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: monitor-all-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: monitor-all
subjects:
- apiGroup: rbac.authorization.k8s.io
  kind: Group
  name: monitoring
EOF

sleep 3   # give the aggregation controller a beat
kubectl get clusterrole monitor-all -o yaml | sed -n '/^rules:/,$p'

# impersonation proof; --as-group always rides on an --as user
kubectl auth can-i list nodes --as=jane --as-group=monitoring \
  | tee /root/r2-4-cani.txt
kubectl auth can-i delete pods -A --as=jane --as-group=monitoring || true  # expect: no

echo "done; run: bash lab.sh verify"
