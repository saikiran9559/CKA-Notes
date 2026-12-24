# Drill 14: Convert an Ingress WITH TLS to Gateway + HTTPRoute

**Domain:** Services & Networking | **Difficulty:** Hard | **Time:** ~15 min
**Quick Reference:** [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) | [TLS Configuration Guide](https://gateway-api.sigs.k8s.io/guides/tls/) | [HTTP Routing Guide](https://gateway-api.sigs.k8s.io/guides/http-routing/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok), internet for the CRDs

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `project-store` serves `store.example.com` over HTTPS
through the legacy Ingress `store` (read it:
`/opt/course/r14/old-ingress.yaml`). Convert it 1:1 to Gateway API.
The TLS secret `store-tls` already exists; REUSE it.

1. Create Gateway `store-gateway` (gatewayClassName `nginx`) with
   ONE listener: name `https`, protocol HTTPS, port 443, hostname
   `store.example.com`, TLS terminated with the EXISTING secret
   `store-tls`
2. Create HTTPRoute `store` replicating the Ingress rules:
   - hostname `store.example.com`
   - `/` (Prefix) to `store-web` port 80
   - `/cart` (Prefix) to `store-cart` port 80
3. Nothing TLS-related goes on the HTTPRoute. If you find yourself
   looking for a certificate field on the route: stop, re-read the
   Gateway listener spec. That is the whole lesson.
4. Delete the old Ingress `store`

## Acceptance criteria

- [ ] Gateway listener: HTTPS/443, hostname, mode Terminate, certificateRefs -> store-tls
- [ ] HTTPRoute carries hostname + the two path/backend pairs and NO tls config
- [ ] Old Ingress deleted; secret store-tls untouched

## Hints

<details><summary>Hint 1: who owns what in Gateway API</summary>
Ingress mixed routing and TLS in one object. Gateway API splits
them: the GATEWAY (infrastructure) owns listeners, ports and
certificates (`listeners[].tls.certificateRefs`); the HTTPROUTE
(application) owns hostnames, matches and backends. There is NO
certificate field anywhere in HTTPRoute, by design.
</details>

<details><summary>Hint 2: mapping table</summary>
Ingress -> Gateway API:
`spec.tls[].secretName` -> Gateway `listeners[].tls.certificateRefs[].name`
`spec.tls[].hosts` + `rules[].host` -> listener `hostname` + route `hostnames`
`rules[].http.paths[]` -> route `rules[].matches[].path` + `backendRefs`
`ingressClassName` -> `gatewayClassName` (via the Gateway).
</details>
