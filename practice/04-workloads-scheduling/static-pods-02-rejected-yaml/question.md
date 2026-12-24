# Scenario 02: Manifest in the right place, pod still missing

**Domain:** static-pods | **Difficulty:** Hard | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (pod confirmed absent). Start your timer!`

## Task

A static pod manifest `cache-static.yaml` sits in the CORRECT
directory (`/etc/kubernetes/manifests/`), yet no pod named
`cache-static` ever appears, and kubectl shows no trace of it.

Find out why the kubelet refuses it, fix the manifest IN PLACE,
and get the pod Running. The pod must end up running
`redis:7.2-alpine` with its container port 6379.

## Acceptance criteria

- [ ] pod `cache-static-<node>` Running
- [ ] manifest still at /etc/kubernetes/manifests/cache-static.yaml
- [ ] container image redis:7.2-alpine, containerPort 6379

## Hints

<details><summary>Hint 1: where rejection errors live</summary>
A manifest the kubelet cannot parse produces NOTHING in kubectl;
the error exists in exactly one place:
`journalctl -u kubelet --no-pager | grep -i cache` (or tail the
recent lines). Look for "could not process manifest" / decode /
unmarshal wording; it names the file and often the field.
</details>

<details><summary>Hint 2: validating your fix without waiting</summary>
`k apply --dry-run=server -f /etc/kubernetes/manifests/cache-static.yaml`
abuses the apiserver as a YAML validator: its error messages name
the exact bad field and expected type, far clearer than the
kubelet's journal. When dry-run passes, the kubelet will accept it
too (give it a few seconds after saving).
</details>
