# Q5: Gateway API with TLS termination and HTTP redirect

**Domain:** Services & Networking | **Weight:** 7% | **Time:** ~14 min
**Quick Reference:** [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) | [TLS Configuration Guide](https://gateway-api.sigs.k8s.io/guides/tls/) | [HTTP Redirects and Rewrites](https://gateway-api.sigs.k8s.io/guides/http-redirect-rewrite/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
(Setup installs the Gateway API CRDs, it needs internet.)

## Task

Project West serves `web.west.example.com` (Deployment+Service
`web`, port 80, Namespace `project-west`). The security team wants
TLS terminated at the Gateway and all plain HTTP redirected. A
certificate and key are at `/opt/course/5/web.crt` and
`/opt/course/5/web.key`.

1. Create TLS Secret `web-tls` in `project-west` from those files
2. Create Gateway `web-gateway` in `project-west`
   (gatewayClassName `nginx`) with TWO listeners:
   - name `http`, protocol HTTP, port 80
   - name `https`, protocol HTTPS, port 443, hostname
     `web.west.example.com`, TLS mode Terminate using `web-tls`
3. HTTPRoute `web-route`: attached ONLY to the `https` listener
   (use sectionName), hostname `web.west.example.com`, all traffic
   to Service `web` port 80
4. HTTPRoute `web-redirect`: attached ONLY to the `http` listener,
   no backends; a RequestRedirect filter to scheme `https` with
   statusCode 301

No Gateway controller is installed; you are graded on the spec.

## Acceptance criteria

- [ ] Secret `web-tls` is kubernetes.io/tls with the provided pair
- [ ] Gateway listeners http:80 and https:443 with Terminate + certificateRef web-tls
- [ ] web-route: parentRef sectionName https, backend web:80
- [ ] web-redirect: parentRef sectionName http, RequestRedirect https 301, no backendRefs

## Hints

<details><summary>Hint 1: TLS lives on the LISTENER</summary>
Gateway API docs "TLS configuration": the https listener carries
`tls: {mode: Terminate, certificateRefs: [{name: web-tls}]}`.
The Route never sees certificates; it attaches beneath the
listener via `parentRefs[].sectionName`.
</details>

<details><summary>Hint 2: the redirect route</summary>
Docs "HTTP redirects and rewrites": a rule with
`filters: [{type: RequestRedirect, requestRedirect: {scheme: https,
statusCode: 301}}]` and NO backendRefs. Attaching it to the http
listener only (sectionName: http) is what prevents a redirect loop.
</details>
