#!/usr/bin/env bash
# Q17 solution.
# Exam path:
#   kubectl kustomize /opt/course/17/api-gateway/staging   # read the build
# Steps:
#   1. drop configmap.yaml from base resources + delete the file
#   2. add hpa.yaml (autoscaling/v2) to base
#   3. prod: patch /spec/maxReplicas to 6
#   4. apply -k both overlays AND delete the ConfigMap from the
#      cluster manually: apply does NOT prune removed resources.
# The deployment already has cpu requests; without requests the HPA
# TARGETS column would show <unknown> and never scale.
set -euo pipefail

B=/opt/course/17/api-gateway

# 1. remove the ConfigMap from the base
rm "$B/base/configmap.yaml"
cat > "$B/base/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
- hpa.yaml
EOF

# 2. the HPA in base (staging values)
cat > "$B/base/hpa.yaml" <<'EOF'
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: api-gateway
spec:
  scaleTargetRef:
    apiVersion: apps/v1
    kind: Deployment
    name: api-gateway
  minReplicas: 2
  maxReplicas: 4
  metrics:
  - type: Resource
    resource:
      name: cpu
      target:
        type: Utilization
        averageUtilization: 50
EOF

# 3. prod overrides only maxReplicas
cat > "$B/prod/hpa-patch.yaml" <<'EOF'
apiVersion: autoscaling/v2
kind: HorizontalPodAutoscaler
metadata:
  name: api-gateway
spec:
  maxReplicas: 6
EOF
cat > "$B/prod/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
namespace: api-gateway-prod
resources:
- ../base
patches:
- path: hpa-patch.yaml
EOF

# 4. apply, then remove the orphaned ConfigMap (no pruning!)
kubectl apply -k "$B/staging"
kubectl apply -k "$B/prod"
kubectl delete cm horizontal-scaling-config -n api-gateway-staging --ignore-not-found
kubectl delete cm horizontal-scaling-config -n api-gateway-prod --ignore-not-found

kubectl get hpa -n api-gateway-staging
kubectl get hpa -n api-gateway-prod
echo "done; run: bash lab.sh verify"
