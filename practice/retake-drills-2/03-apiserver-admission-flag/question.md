# Drill 2-3: Flip an apiserver flag and live to tell about it

**Domain:** Cluster Architecture | **Difficulty:** Medium | **Time:** ~12 min
**Quick Reference:** [Admission Controllers](https://kubernetes.io/docs/reference/access-authn-authz/admission-controllers/) | [kube-apiserver flags](https://kubernetes.io/docs/reference/command-line-tools-reference/kube-apiserver/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The platform team wants namespaces to be created automatically
whenever a workload references one that does not exist yet.

1. Enable the `NamespaceAutoProvision` admission plugin on the
   kube-apiserver. The apiserver is a static pod; its manifest is
   the only thing you may touch.
   - the already-enabled plugin(s) on the flag (e.g.
     `NodeRestriction`) MUST remain enabled
2. Wait until the apiserver is serving again (know how to watch it
   come back WITHOUT kubectl: `crictl ps -a | grep apiserver`).
3. Prove the plugin works: create Deployment `auto-web`
   (image `nginx:1.27`, 1 replica) in Namespace `auto-team` WITHOUT
   creating the namespace first; the admission plugin must create it
   for you.

## Acceptance criteria

- [ ] --enable-admission-plugins carries NodeRestriction AND NamespaceAutoProvision
- [ ] apiserver healthy (`kubectl get --raw /readyz` returns ok)
- [ ] Namespace auto-team exists without ever running `kubectl create ns`
- [ ] Deployment auto-web ready in auto-team

## Hints

<details><summary>Hint 1: where and what to edit</summary>
`/etc/kubernetes/manifests/kube-apiserver.yaml`, find
`--enable-admission-plugins=NodeRestriction` and extend it
comma-separated:
`--enable-admission-plugins=NodeRestriction,NamespaceAutoProvision`.
Saving the file makes the kubelet restart the pod; kubectl goes dark
for 20-60s. That silence is normal, not a mistake.
</details>

<details><summary>Hint 2: when it does not come back</summary>
A typo in the manifest = apiserver gone for good, kubectl dead. Use
the container runtime directly: `crictl ps -a | grep kube-apiserver`
shows the exited container; `crictl logs <id>` prints the bad-flag
error. Fix the manifest, the kubelet retries automatically. (Also:
`kubectl -f` the manifest BEFORE editing to /tmp as your own backup;
muscle memory worth having.)
</details>
