# Probes: liveness, readiness, startup

When it shows up: "add a liveness probe running command X", a
container restart-looping because of an aggressive probe, or a pod
Running but not receiving traffic.

## The three probes and what failing them does

| Probe | On failure | Use |
|---|---|---|
| livenessProbe | container RESTARTED | detect hung processes |
| readinessProbe | pod removed from Service ENDPOINTS (no restart) | not ready for traffic yet/now |
| startupProbe | restart, and other probes wait until it passes | slow starters; stops liveness killing a booting app |

The distinction questions test: liveness failure restarts, readiness
failure only gates traffic. A pod failing readiness shows Running but
its Service has one fewer endpoint.

## Handlers (same three for every probe)

```yaml
    livenessProbe:
      exec:
        command: ["cat", "/tmp/healthy"]
    readinessProbe:
      httpGet:
        path: /ready
        port: 8080
    startupProbe:
      tcpSocket:
        port: 3306
```

## Tuning fields and their defaults

`initialDelaySeconds` 0, `periodSeconds` 10, `timeoutSeconds` 1,
`failureThreshold` 3, `successThreshold` 1. So an untuned liveness
probe kills a container ~30s after it starts failing (3 x 10s), and
a slow app needs `initialDelaySeconds` or a startupProbe to survive
boot.
