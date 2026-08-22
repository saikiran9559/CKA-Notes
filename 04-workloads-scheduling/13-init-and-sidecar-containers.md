# Init containers and native sidecars

When it shows up: "add an init container that waits for service X",
a pod stuck in `Init:0/1`, or (2025) running a log agent alongside
the app.

## Init containers

`initContainers` sits under `spec` at the same level as `containers`,
same fields per entry. They run SEQUENTIALLY, each to completion,
before app containers start; a failing one restarts per the pod's
`restartPolicy` (default Always), which is what `Init:Error` ->
`Init:CrashLoopBackOff` in `kgp` means.

```yaml
spec:
  initContainers:
  - name: <init-container-name>
    image: <image>
    command: ["sh", "-c", "until nslookup <svc-name>; do sleep 2; done"]
  containers:
  - name: <container-name>
    image: <image>
```

Logs of a stuck init: `k logs <pod-name> -c <init-container-name>`.

## Native sidecars (the 2025 way)

A sidecar is now an INIT container with a restartPolicy of its own:

```yaml
  initContainers:
  - name: <sidecar-name>
    image: <image>
    restartPolicy: Always    # THE line that makes it a sidecar
```

Effect: starts before the app containers like any init container,
but keeps RUNNING alongside them and stops after them. Before this,
sidecars were ordinary extra entries under `containers` with no
ordering guarantees; know both shapes, answer with the init+
restartPolicy form when the question says "sidecar".
