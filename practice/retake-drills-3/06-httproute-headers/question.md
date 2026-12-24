# Drill 3-6: Canary by header, not by weight

**Domain:** Services & Networking | **Difficulty:** Hard | **Time:** ~15 min
**Quick Reference:** [Gateway API](https://kubernetes.io/docs/concepts/services-networking/gateway/) | [HTTPRoute matches and filters](https://gateway-api.sigs.k8s.io/api-types/httproute/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok), internet for the CRDs and controller images

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`
Setup installs NGINX Gateway Fabric; the gateway `edge` (Namespace
`web`, hostname `shop.example.com`) answers on NodePort **30080**:

```bash
curl -s -H 'Host: shop.example.com' http://localhost:30080/
```

## Task

Two podinfo builds run in Namespace `web`: Services `web-main` and
`web-beta` (both port 9898; podinfo answers `/` with JSON containing
its pod `hostname`, and `/headers` echoes the request headers it
received). Route traffic by HEADER, the weighted split's sibling:

Create HTTPRoute `shop` in `web`, attached to Gateway `edge`,
hostname `shop.example.com`:

1. Requests carrying header `x-beta: yes` go to `web-beta:9898`;
   additionally, a filter must ADD the request header `x-env: beta`
   before forwarding (the beta build expects it).
2. All other requests go to `web-main:9898`.
3. Both rules match path `/` (PathPrefix). No weights anywhere; the
   header decides. (Precedence note: Gateway API ranks the rule WITH
   the header match as more specific, so ordering cannot save you if
   the matches are wrong.)

## Acceptance criteria

- [ ] curl / -> response hostname starts with web-main
- [ ] curl / with x-beta: yes -> hostname starts with web-beta
- [ ] curl /headers with x-beta: yes -> shows X-Env: beta added by the filter
- [ ] no weights used; two rules, one with the header match

## Hints

<details><summary>Hint 1: match shape</summary>
A rule's `matches` entry can combine path AND headers:

```yaml
  - matches:
    - path: {type: PathPrefix, value: /}
      headers:
      - name: x-beta
        value: "yes"
```

Header NAMES match case-insensitively; the VALUE is exact.
</details>

<details><summary>Hint 2: the filter</summary>
Filters sit per-rule next to backendRefs:

```yaml
    filters:
    - type: RequestHeaderModifier
      requestHeaderModifier:
        add:
        - name: x-env
          value: beta
```

Test exactly like the grader:
`curl -s -H 'Host: shop.example.com' -H 'x-beta: yes'
http://localhost:30080/headers` and look for `X-Env`.
</details>
