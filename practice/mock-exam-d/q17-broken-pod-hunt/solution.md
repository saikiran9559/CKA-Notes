# Q17 walkthrough: hunt the broken Pods across the cluster

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Cluster-wide triage has two phases: SWEEP, then CLASSIFY. The sweep
must use the STATUS column of `kubectl get pods -A`, not just phase
field-selectors, because a CrashLoopBackOff pod has phase `Running`;
filtering on `status.phase=Failed` alone silently misses it. The
classification question for every broken pod is "who owns it":
`.metadata.ownerReferences` empty means standalone, safe to delete,
nothing will recreate it; an ownerReference pointing at a Job (or
ReplicaSet, etc.) means a controller is involved, deletion either
destroys evidence or triggers recreation, and deleting the OWNER
cascades to the pod. This task plants three broken pods: two
standalone (delete) and one owned by a Job (keep for the
postmortem).

## Step 1: capture the list BEFORE touching anything

```bash
kubectl get pods -A --no-headers \
  | grep -E 'CrashLoopBackOff|ImagePullBackOff|ErrImagePull|Error|Pending|Failed' \
  | awk '{print $1"/"$2}' > /opt/course/17/broken.txt
cat /opt/course/17/broken.txt
```

Expected: exactly three `namespace/pod-name` lines. The grep covers
the whole unhealthy family: back-off states (which hide behind phase
Running), pull errors, plus Pending and Failed phases. Writing the
file FIRST matters twice: the task dictates it, and once you start
deleting pods the evidence list can no longer be reproduced.

## Step 2: classify each pod by ownership, delete only standalone

```bash
for ENTRY in $(cat /opt/course/17/broken.txt); do
  NS=${ENTRY%%/*}; POD=${ENTRY##*/}
  OWNER=$(kubectl get pod "$POD" -n "$NS" -o jsonpath='{.metadata.ownerReferences[0].kind}' 2>/dev/null)
  if [ -z "$OWNER" ]; then
    echo "standalone -> deleting $ENTRY"
    kubectl delete pod "$POD" -n "$NS"
  else
    echo "owned by $OWNER -> keeping $ENTRY (postmortem)"
  fi
done
```

Expected: two `standalone -> deleting ...` lines and one `owned by
Job -> keeping ...` line. The jsonpath reads the FIRST
ownerReference's kind; empty output is the standalone signal. Doing
this per pod instead of deleting the whole list is the graded
judgment: the Job's failed pod is postmortem evidence, and the Job
itself must also stay (deleting it would cascade to the pod).

## Step 3: confirm the final state

```bash
kubectl get pods -A | grep -E 'hunt-' || true
```

Expected: only the Job-owned broken pod remains from the planted
set; the two standalone ones are gone. The `|| true` keeps the
script alive if the grep finds nothing unexpected. A full
`kubectl get pods -A` glance also confirms no healthy workload was
touched.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: `broken.txt` lists exactly the 3 unhealthy pods,
the two standalone ones are deleted, the Job and its failed pod
survive, and nothing healthy was harmed.

## What to remember for the exam

- Sweep with `kubectl get pods -A` and read STATUS;
  `--field-selector=status.phase=Failed` misses CrashLoopBackOff
  (phase Running) and is only a supplement, never the whole sweep.
- Before deleting ANY pod, check
  `-o jsonpath='{.metadata.ownerReferences}'`: empty = standalone,
  gone forever once deleted; present = a controller owns it.
- Deleting an owned pod usually triggers recreation (ReplicaSet) or
  destroys evidence (Job); deleting the owner cascades to its pods.
- In triage tasks, write the findings file BEFORE mutating the
  cluster; order is part of the grading and of real incident
  practice.
- The unhealthy grep family worth memorizing:
  CrashLoopBackOff, ImagePullBackOff, ErrImagePull, Error, Pending,
  Failed.
