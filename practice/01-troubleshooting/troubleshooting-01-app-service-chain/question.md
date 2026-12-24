# Scenario 01: Users cannot reach the app (service chain)

**Domain:** Troubleshooting | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (fault confirmed). Start your timer!`

## Task

In namespace `shop`, a deployment `web` serves nginx, and a Service
`web-svc` is supposed to expose it inside the cluster. Users report
total outage; a test pod `client` sits in the same namespace.

Fix the SERVICE so that:

```bash
k exec client -n shop -- curl -s --max-time 2 http://web-svc
```

returns the nginx welcome page.

Constraints: do NOT modify the deployment or the client pod; the
fault(s) are entirely in the Service.

## Acceptance criteria

- [ ] curl from `client` to `http://web-svc` returns HTML
- [ ] `web-svc` has non-empty Endpoints
- [ ] deployment `web` untouched

## Hints

<details><summary>Hint 1: start at the service</summary>
`k describe svc web-svc -n shop`. Endpoints: none = selector does
not match any pod labels. Compare `k get po -n shop --show-labels`
with the service selector. That is fault number one.
</details>

<details><summary>Hint 2: endpoints exist but curl times out</summary>
Second fault: compare the service's targetPort with the port nginx
actually listens on inside the pod (80). Wrong targetPort = traffic
arrives at a closed port.
</details>
