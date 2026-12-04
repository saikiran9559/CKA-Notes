# Scenario 01: Expose an app through Gateway + HTTPRoute

**Domain:** gateway-api | **Difficulty:** Medium | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `gw-demo` contains a deployment `web` exposed by Service
`web-svc` on port 80. A GatewayClass named `nginx-class` already
exists. Wire up the Gateway API chain:

1. Create a Gateway named `main-gw` in namespace `gw-demo`:
   - uses GatewayClass `nginx-class`
   - one listener named `http`, protocol `HTTP`, port `80`
2. Create an HTTPRoute named `web-route` in namespace `gw-demo`:
   - attached to `main-gw` (parentRefs)
   - hostname `www.example.com`
   - one rule matching path prefix `/` whose backend is
     `web-svc` port `80`

Do not modify the GatewayClass, deployment, or Service. (The
Gateway will not become Programmed; no controller is installed,
and that is expected.)

## Acceptance criteria

- [ ] Gateway main-gw: right class, listener http/HTTP/80
- [ ] HTTPRoute web-route: parentRef main-gw, hostname
      www.example.com, PathPrefix /, backend web-svc:80

## Hints

<details><summary>Hint 1: where the YAML lives</summary>
kubernetes.io search "gateway" -> Concepts > Services, Load
Balancing, and Networking > Gateway. The page has copyable Gateway
and HTTPRoute examples; edit names. apiVersion for both:
gateway.networking.k8s.io/v1.
</details>

<details><summary>Hint 2: the three-object mental model</summary>
GatewayClass = which controller implements it (given).
Gateway = the entry point: class + listeners (name/protocol/port).
HTTPRoute = the rules: parentRefs names the Gateway, hostnames
filter, rules match paths and point at backendRefs (a Service +
port). The route attaches TO the gateway, never the reverse.
</details>
