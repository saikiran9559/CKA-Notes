# Deployments: rollouts and rollbacks

When it shows up: "update the image and verify the rollout", "roll
back to the previous version", "scale to N", or a rollout stuck
because of a typoed image. Daily-work object, but the exam tests the
rollout command family that GitOps pipelines normally hide from you.

## The imperative family (all exam speed)

```sh
k create deploy <deploy-name> --image=<image> --replicas=<n> $do > deploy.yaml
k scale deploy <deploy-name> --replicas=<n>
k set image deploy/<deploy-name> <container-name>=<image>   # container NAME, not deploy name
k rollout status deploy/<deploy-name>     # blocks until done or stuck
k rollout history deploy/<deploy-name>    # revisions
k rollout undo deploy/<deploy-name>                       # back one revision
k rollout undo deploy/<deploy-name> --to-revision=<n>     # back to a specific one
k rollout restart deploy/<deploy-name>    # re-roll same spec (bounce pods)
```

The `set image` trap: the left side of `=` is the CONTAINER name from
the pod template, not the deployment name. Check it with
`k get deploy <deploy-name> -o jsonpath='{.spec.template.spec.containers[*].name}'`.

## How a rollout works (one paragraph)

Every pod-template change creates a NEW ReplicaSet and scales it up
while the old one scales down; old ReplicaSets stick around at 0
replicas as the rollback history (`k get rs` shows them). Scaling
alone (`k scale`) is NOT a template change: no new ReplicaSet, no new
revision.

## Strategy

```yaml
spec:
  strategy:
    type: RollingUpdate        # default
    rollingUpdate:
      maxSurge: 25%            # extra pods allowed above desired
      maxUnavailable: 25%      # pods allowed missing during the roll
  # type: Recreate             # kill all, then start new (downtime)
```

Questions quoting "no more than X pods unavailable" or "at most Y
extra pods" are asking for these two numbers (absolute values work
too: `maxSurge: 1`).

## Revision history

- `revisionHistoryLimit` (default 10) controls how many old
  ReplicaSets are kept, which bounds how far undo can reach.
- CHANGE-CAUSE column comes from the
  `kubernetes.io/change-cause` annotation; set it after a change if
  the question asks the history to be readable
  (`k annotate deploy <deploy-name> kubernetes.io/change-cause="<text>"`).
- Undo does not delete a revision; it creates a NEW revision with the
  old template.

## The stuck-rollout drill

Typoed image -> new pods ImagePullBackOff -> `k rollout status`
hangs, but the OLD pods are still serving (RollingUpdate keeps them
until replacements are Ready). Fix: `k rollout undo
deploy/<deploy-name>`, then correct the image properly. Diagnose with
`k describe po <pod-name>` on one of the new pods.

ReplicaSet mechanics and the bare-RS traps live in
[03-replicaset-imperative.md](03-replicaset-imperative.md).
