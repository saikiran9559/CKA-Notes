# Q17 walkthrough: Kustomize, swap a ConfigMap scaler for an HPA

`solution.sh` runs the change end to end; this file explains each
step and WHY every dictated field looks the way it does.

## The mental model first

Kustomize is base plus overlays: shared manifests live in `base/`,
and each environment's `kustomization.yaml` pulls in `../base` and
patches only what differs. So the HPA with the common values (min 2,
max 4, 50% CPU) belongs in base, and prod carries a tiny patch that
only changes `maxReplicas` to 6. The sharpest trap in this task:
`kubectl apply -k` does NOT prune. Removing the ConfigMap from the
config stops it being created in the future, but the copy already in
the cluster stays until you delete it yourself, in BOTH namespaces.

## Step 1: read the current build before editing

```bash
kubectl kustomize /opt/course/17/api-gateway/staging
```

Expected: the rendered YAML, including the ConfigMap
`horizontal-scaling-config` and the Deployment `api-gateway`. Now
you know what the base produces and what must disappear.

## Step 2: remove the ConfigMap from the base

```bash
B=/opt/course/17/api-gateway
rm "$B/base/configmap.yaml"
cat > "$B/base/kustomization.yaml" <<'EOF'
apiVersion: kustomize.config.k8s.io/v1beta1
kind: Kustomization
resources:
- deployment.yaml
- hpa.yaml
EOF
```

Two edits, both required: delete the file AND drop it from the
`resources:` list (a dangling resources entry makes every build
fail). The list already names `hpa.yaml`, created next.

## Step 3: add the HPA to the base

```bash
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
```

Field reasoning: `autoscaling/v2` is the API that supports the
`metrics` list; "50% average CPU utilisation" maps to type Resource,
name cpu, target type Utilization, averageUtilization 50.
`scaleTargetRef` points at the Deployment by kind and name. The
Deployment already sets cpu requests; without requests the HPA
TARGETS column would show `<unknown>` and never scale.

## Step 4: give prod its max 6 override

```bash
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
```

The patch file is a strategic merge patch: same apiVersion, kind and
name identify the target, and only `spec.maxReplicas` is stated, so
min 2 and the CPU metric stay inherited from base. The prod
kustomization keeps `namespace: api-gateway-prod` and adds the
`patches:` entry.

## Step 5: apply both overlays, then delete the orphan

```bash
kubectl apply -k "$B/staging"
kubectl apply -k "$B/prod"
kubectl delete cm horizontal-scaling-config -n api-gateway-staging --ignore-not-found
kubectl delete cm horizontal-scaling-config -n api-gateway-prod --ignore-not-found
```

Expected: the HPAs created, Deployments unchanged, then two
`configmap ... deleted` lines. The manual deletes are the step most
people skip: apply -k never removes objects that vanished from the
config, so the old ConfigMap would silently stay in both namespaces
and fail the acceptance criteria.

## Step 6: prove it

```bash
kubectl get hpa -n api-gateway-staging
kubectl get hpa -n api-gateway-prod
bash lab.sh verify
```

Expected: staging shows MINPODS 2 / MAXPODS 4, prod shows 2 / 6,
both targeting Deployment api-gateway, and the verifier confirms the
ConfigMap is gone from the builds and from the cluster.

## What to remember for the exam

- `kubectl apply -k` does not prune. Removing a resource from
  Kustomize config means you must also `kubectl delete` it from the
  cluster, in every namespace it was applied to.
- Removing a base resource is two edits: delete the file and remove
  its line from `resources:`; forgetting either breaks the build.
- Common values go in base; an overlay patch names apiVersion, kind
  and metadata.name and states only the fields that change.
- HPA with a utilisation target needs `autoscaling/v2` and cpu
  requests on the target pods, otherwise TARGETS shows `<unknown>`.
- Always `kubectl kustomize <overlay>` to check the render before
  and after editing; it catches YAML mistakes without touching the
  cluster.
