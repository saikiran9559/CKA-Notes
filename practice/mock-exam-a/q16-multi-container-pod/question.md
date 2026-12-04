# Q16: Multi-container Pod with a shared volume

**Domain:** Workloads & Scheduling | **Weight:** 5% | **Time:** ~10 min
**Quick Reference:** [Pods](https://kubernetes.io/docs/concepts/workloads/pods/) | [Expose Pod Information to Containers](https://kubernetes.io/docs/tasks/inject-data-application/environment-variable-expose-pod-information/) | [Volumes (emptyDir)](https://kubernetes.io/docs/concepts/storage/volumes/#emptydir)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Create a Pod named `multi-container-playground` in Namespace
`default` with three containers:

1. The Pod has a volume attached and mounted into EACH container.
   The volume must not be persisted and not be shared with other
   Pods.
2. Container `c1` of image `nginx:1-alpine` should have the name of
   the node where the Pod runs available as environment variable
   `MY_NODE_NAME`.
3. Container `c2` of image `busybox:1.36` should write the output of
   the `date` command into file `date.log` in the shared volume,
   every second. You can use
   `while true; do date >> /your/vol/path/date.log; sleep 1; done`.
4. Container `c3` of image `busybox:1.36` should constantly stream
   the content of `date.log` from the shared volume to stdout. You
   can use `tail -f /your/vol/path/date.log`.

Check the logs of container `c3` to confirm the setup works.

## Acceptance criteria

- [ ] Pod running 3/3 with containers c1, c2, c3 and the dictated images
- [ ] emptyDir volume mounted in all three containers
- [ ] MY_NODE_NAME in c1 equals the node the Pod runs on
- [ ] Logs of c3 show fresh date lines

## Hints

<details><summary>Hint 1: the volume type</summary>
"not persisted, not shared with other Pods" = `emptyDir: {}`.
</details>

<details><summary>Hint 2: the node name env var</summary>
Downward API, docs search "environment variable expose pod fields":
`valueFrom.fieldRef.fieldPath: spec.nodeName`. A hardcoded value
fails the check if the pod lands on the other node, and is wrong
anyway.
</details>
