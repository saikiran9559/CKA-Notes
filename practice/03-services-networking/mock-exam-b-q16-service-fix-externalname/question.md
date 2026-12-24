# Q16: Service without endpoints, plus an ExternalName bridge

**Domain:** Services & Networking / Troubleshooting | **Weight:** 5% | **Time:** ~10 min
**Quick Reference:** [Debug Services](https://kubernetes.io/docs/tasks/debug/debug-application/debug-service/) | [Service (ExternalName)](https://kubernetes.io/docs/concepts/services-networking/service/#externalname)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (service confirmed dead). Start your timer!`

## Task

In Namespace `project-portal` the client Pod `portal-client` cannot
reach `portal-svc:80` although Deployment `portal-api` is Running.

1. Fix Service `portal-svc` WITHOUT modifying the Deployment. After
   the fix, `k -n project-portal exec portal-client -- wget -qO- -T2 portal-svc`
   must return the nginx page.
2. The team also migrates off a legacy database that currently
   lives outside the cluster. Create a Service `legacy-db` in
   `project-portal` of type ExternalName pointing to
   `db.legacy.example.com`, so in-cluster clients can already use
   the stable name `legacy-db.project-portal.svc.cluster.local`.

## Acceptance criteria

- [ ] `portal-svc` has endpoints and serves the client Pod
- [ ] Deployment `portal-api` untouched
- [ ] `legacy-db` is type ExternalName with externalName db.legacy.example.com

## Hints

<details><summary>Hint 1: the endpoint chain</summary>
`k -n project-portal get endpoints portal-svc` is empty. Two
classic causes, and this service has BOTH: compare
`.spec.selector` with the pod labels (typo), and the service
`targetPort` with the port the container actually listens on.
</details>

<details><summary>Hint 2: ExternalName is just DNS</summary>
No selector, no endpoints, no proxying: the cluster DNS returns a
CNAME to the external host. `k create service externalname` exists,
or three lines of YAML with `spec.type: ExternalName` and
`spec.externalName`.
</details>
