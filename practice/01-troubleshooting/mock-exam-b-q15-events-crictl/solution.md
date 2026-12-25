# Q15 walkthrough: event forensics with kubectl and crictl

`solution.sh` runs the whole exercise end to end; this file explains
each step and what the events prove.

## The mental model first

Kubernetes has two separate self-healing loops, and this question
makes you watch each one fire. Delete a POD and the ReplicaSet
controller notices the replica count dropped; it creates a brand-new
pod with a NEW name, which must be scheduled again (Scheduled event,
then Pulled/Created/Started on the node). Kill only the CONTAINER on
the node with crictl and the API server never loses the pod object;
the KUBELET notices the dead container and restarts it in place: same
pod name, restartCount +1, and NO Scheduled event because no
scheduling happened. Events are the evidence trail for both, but they
age out fast, so capture them right after each action.

## Step 1: write the sorted-events script

```bash
cat > /opt/course/15/events.sh <<'EOF'
kubectl get events -A --sort-by=.metadata.creationTimestamp
EOF
sh /opt/course/15/events.sh | tail -5
```

Expected: a chronological event list, newest at the bottom. The task
dictates sorting by `.metadata.creationTimestamp`; `-A` covers all
namespaces. Running it once now confirms the script works before you
rely on it to capture evidence.

## Step 2: delete the pod, capture the ReplicaSet recovery

```bash
POD=$(kubectl get pod -l app=event-dummy -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$POD"
kubectl rollout status deploy/event-dummy --timeout=120s
sleep 3
sh /opt/course/15/events.sh > /opt/course/15/pod-kill.log
```

Expected in `pod-kill.log`: `Killing` for the old pod name, then for
a NEW pod name `Scheduled`, `Pulled`, `Created`, `Started`. The new
name is the tell: the ReplicaSet created a replacement object and the
scheduler had to place it. The `rollout status` wait plus the short
sleep ensure the replacement's events exist before you snapshot them.

## Step 3: kill only the container on node01 with crictl

```bash
NEWPOD=$(kubectl get pod -l app=event-dummy -o jsonpath='{.items[0].metadata.name}')
ssh -o StrictHostKeyChecking=no node01 \
  "CID=\$(crictl ps --name nginx -q | head -1); crictl stop \$CID && crictl rm \$CID"
sleep 10
sh /opt/course/15/events.sh > /opt/course/15/container-kill.log
kubectl get pod "$NEWPOD"      # same pod, RESTARTS incremented
```

Expected: `crictl ps --name nginx -q` prints a container ID; stop and
rm remove it under the kubelet's feet. After ~10 seconds the events
show `Pulled`/`Created`/`Started` again for the SAME pod name, and
crucially NO `Scheduled` event. `kubectl get pod "$NEWPOD"` shows the
same name with RESTARTS now 1. That absence of a Scheduled event is
the whole point: the kubelet repaired the pod locally, the control
plane never created a new object.

## Step 4: write down the finding

```bash
cat > /opt/course/15/finding.txt <<'EOF'
pod delete: the ReplicaSet created a brand-new pod (new name, Scheduled event).
container kill: the kubelet restarted the container inside the SAME pod (restartCount +1, no scheduling).
EOF
```

One line per recovery path, naming the ACTOR (ReplicaSet vs kubelet)
and the observable difference (new pod + Scheduled vs same pod +
restart count). That is exactly what the grader looks for.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: events.sh runs and sorts correctly, pod-kill.log
shows the scheduler/kubelet chain for a replacement pod,
container-kill.log shows an in-place container restart, finding.txt
distinguishes the two.

## What to remember for the exam

- The sorted-events one-liner is a recurring exam ask:
  `kubectl get events -A --sort-by=.metadata.creationTimestamp`.
- Pod deleted -> ReplicaSet makes a NEW pod (new name, Scheduled
  event). Container killed -> kubelet restarts IN the same pod
  (restartCount +1, no Scheduled event). Name which actor recovered.
- crictl lives on the NODE: ssh first, then
  `crictl ps --name <container> -q` to get the ID, `crictl stop` and
  `crictl rm` to kill it.
- Events age out within minutes; run your capture command
  immediately after the action, not at the end of the task.
- When a task says "write the command into a script", test the
  script by running it; a file that exists but errors scores zero.
