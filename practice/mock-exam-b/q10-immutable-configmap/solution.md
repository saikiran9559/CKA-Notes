# Q10 walkthrough: the ConfigMap that cannot be edited

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A ConfigMap with `immutable: true` can never be updated, only
deleted and recreated. That is a feature: the kubelet stops watching
immutable objects (a performance win on big clusters) and nobody can
hot-patch production config by accident. The intended ops pattern is
VERSIONED names: ship `app-config-v2`, point the workload at it,
roll out, delete the old one. Second fact this question leans on:
environment variables are snapshot at container START, so even a
mutable ConfigMap edit would never reach running containers; a
rollout is always required for env changes.

## Step 1: reproduce the colleague's rejection

```bash
kubectl -n project-config edit cm app-config
```

Expected on save:

```
data: Forbidden: field is immutable when `immutable` is set
```

The apiserver, not RBAC, is refusing. That exact wording points at
the `immutable` field.

## Step 2: confirm the root cause

```bash
kubectl -n project-config get cm app-config -o yaml | grep immutable
```

Expected: `immutable: true`. Root cause found: this object can never
be updated. The only path forward is a new ConfigMap and a rollout,
which is exactly what the task dictates.

## Step 3: create the versioned replacement

```bash
kubectl apply -f - <<'EOF'
apiVersion: v1
kind: ConfigMap
metadata:
  name: app-config-v2
  namespace: project-config
immutable: true
data:
  DB_HOST: db.prod.internal      # the fix
  APP_MODE: production           # carried over unchanged
EOF
```

Field by field:

- `name: app-config-v2`: the versioned-name pattern the task asks
  for; never reuse the old name while pods may still reference it.
- `immutable: true`: the task says the new one must ALSO be
  immutable; note it sits at the top level, next to `data`, not
  inside it.
- `DB_HOST: db.prod.internal` is the corrected value; `APP_MODE`
  must be copied over unchanged or envFrom would silently drop it.

## Step 4: switch the Deployment and roll out

```bash
kubectl -n project-config patch deploy web --type json -p '[
  {"op": "replace",
   "path": "/spec/template/spec/containers/0/envFrom/0/configMapRef/name",
   "value": "app-config-v2"}
]'
kubectl rollout status -n project-config deploy/web --timeout=120s
```

Expected: `deployment "web" successfully rolled out`. The JSON patch
replaces exactly one field: the envFrom configMapRef name. Because
that is a pod-template change, the Deployment recreates its pods,
and only those NEW containers snapshot the new env values.

## Step 5: delete the old ConfigMap

```bash
kubectl -n project-config delete cm app-config
```

Expected: `configmap "app-config" deleted`. Safe NOW because the
rollout finished; no running pod references it anymore. Deleting it
before the rollout completed could strand a restarting pod.

## Step 6: prove the live environment

```bash
kubectl -n project-config exec deploy/web -- sh -c 'env | grep -E "DB_HOST|APP_MODE"'
```

Expected:

```
DB_HOST=db.prod.internal
APP_MODE=production
```

This checks the actual container, not the manifest: the env snapshot
inside a running pod is the only proof that the rollout carried the
change.

## Step 7: run the grader

```bash
bash lab.sh verify
```

Expected: all checks green: v2 immutable with both keys, Deployment
pointing at it, old ConfigMap gone, live env correct.

## What to remember for the exam

- "Forbidden: field is immutable" on a ConfigMap/Secret means
  `immutable: true`; the only fix is delete-and-recreate or, better,
  a new versioned name plus a rollout.
- `immutable` is a top-level field, a sibling of `data`, not inside
  it.
- Env vars are snapshot at container start; ANY env change needs a
  pod restart, even from a mutable ConfigMap.
- Order matters: create new, repoint workload, rollout, THEN delete
  the old object.
- Verify inside the container with `exec ... env`, not just in the
  YAML; the grader (and real life) cares about the running state.
