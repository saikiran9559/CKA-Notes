# Q14: Ingress with TLS

**Domain:** Services & Networking | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Ingress (TLS)](https://kubernetes.io/docs/concepts/services-networking/ingress/#tls) | [Secrets (TLS Secrets)](https://kubernetes.io/docs/concepts/configuration/secret/#tls-secrets)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The shop of Project Venus must be reachable via HTTPS. A
certificate and key for `shop.venus.example.com` are provided at
`/opt/course/14/shop.crt` and `/opt/course/14/shop.key`. The app
already runs as Deployment+Service `shop` (port 80) in Namespace
`project-venus`.

1. Create a TLS Secret named `shop-tls` in `project-venus` from the
   provided cert and key
2. Create an Ingress named `shop` in `project-venus`:
   - ingressClassName `nginx`
   - TLS enabled for host `shop.venus.example.com` using `shop-tls`
   - rule: host `shop.venus.example.com`, path `/` (Prefix) to
     Service `shop` port 80

No Ingress controller is installed; you are graded on the spec.

## Acceptance criteria

- [ ] Secret `shop-tls` of type kubernetes.io/tls holding exactly this cert/key pair
- [ ] Ingress `shop` with the tls block (host + secretName) and the correct rule

## Hints

<details><summary>Hint 1: the secret in one line</summary>
`k -n project-venus create secret tls shop-tls --cert=/opt/course/14/shop.crt --key=/opt/course/14/shop.key`.
A generic secret with the same files is NOT type kubernetes.io/tls
and fails the check.
</details>

<details><summary>Hint 2: the ingress in one line (or YAML)</summary>
`k -n project-venus create ingress shop --class=nginx --rule="shop.venus.example.com/*=shop:80,tls=shop-tls"`
or copy the "Ingress with TLS" YAML from the docs ("ingress tls"):
spec.tls is a LIST with hosts + secretName next to the rules.
</details>
