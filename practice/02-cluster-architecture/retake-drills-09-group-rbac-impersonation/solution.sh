#!/usr/bin/env bash
# Drill 9 solution.
# Group RBAC in two lines plus the proof. The matrix at play:
#   ClusterRole edit + RoleBinding        = write access, ONE namespace
#   ClusterRole view + ClusterRoleBinding = read access, EVERYWHERE
# Groups come from the authenticator (cert O= field, OIDC claims);
# RBAC only matches the string. Impersonation (--as/--as-group) lets
# an admin test any identity without owning its credentials.
set -euo pipefail

kubectl -n project-dev create rolebinding app-team-edit \
  --clusterrole=edit --group=app-team \
  --dry-run=client -o yaml | kubectl apply -f -

kubectl create clusterrolebinding app-team-view \
  --clusterrole=view --group=app-team \
  --dry-run=client -o yaml | kubectl apply -f -

cat > /opt/course/r9/checks.sh <<'EOF'
kubectl auth can-i create deployments -n project-dev --as=member --as-group=app-team
kubectl auth can-i list pods -n kube-system --as=member --as-group=app-team
kubectl auth can-i delete pods -n kube-system --as=member --as-group=app-team
kubectl auth can-i get secrets -n kube-system --as=member --as-group=app-team
EOF

sh /opt/course/r9/checks.sh || true   # expected: yes, yes, no, no
echo "done; run: bash lab.sh verify"
