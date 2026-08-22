# Autoscaling: HPA, VPA, in-place resize

When it shows up: "create an HPA keeping CPU at 50%, min 2 max 10",
an HPA whose TARGETS column shows `<unknown>`, or (2025) resizing a
pod without restarting it.

## HPA (the exam workhorse)

Imperative does the whole standard task:

```sh
k autoscale deploy <deploy-name> --min=<n> --max=<n> --cpu-percent=<n>
k get hpa
```

Two prerequisites, both are the answer when TARGETS shows
`<unknown>`:

- metrics-server must be running (same dependency as `k top`)
- the workload's containers must declare CPU `requests`; the target
  percentage is computed AGAINST REQUESTS, no requests, no math

Declarative is `autoscaling/v2` with a `metrics:` list
(`resource` -> cpu -> `averageUtilization`); generate the imperative
form first and only reach for YAML when the question needs memory
metrics or custom behavior.

## VPA (know the shape)

Not built in; installed separately (its CRDs plus recommender/
updater/admission components). It adjusts REQUESTS instead of
replica count. Modes: `Off` (recommend only), `Initial` (set at pod
creation), `Recreate`/`Auto` (evict and recreate pods to apply).
Classic quiz line: HPA scales OUT (more pods), VPA scales UP (bigger
pods), and running both on CPU for the same workload fights.

## In-place pod resize (2025)

CPU/memory of a RUNNING pod can now be changed without recreating it
through the pod's `resize` subresource:

```sh
k patch po <pod-name> --subresource resize --patch \
  '{"spec":{"containers":[{"name":"<container-name>","resources":{"requests":{"cpu":"<value>"}}}]}}'
```

Plain `k edit` on resources still rejects; the subresource is the
point of the feature. Verify with `k describe po <pod-name>`
(resources changed, restart count unchanged).
