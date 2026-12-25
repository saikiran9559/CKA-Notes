# Q02 walkthrough: find the Pods first to be terminated

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Under node pressure (memory or disk running out), the kubelet evicts
pods in QoS-class order. Kubernetes assigns every pod exactly one of
three classes based purely on its resource requests and limits:

1. BestEffort: no requests and no limits on any container. These pods
   are always "using more than they requested" and go FIRST.
2. Burstable: some requests set, but not requests == limits
   everywhere. Evicted next, ordered by how far usage exceeds requests.
3. Guaranteed: requests equal limits for every container. Last to go.

So "which pods would probably be terminated first" translates
directly to "which pods have qosClass BestEffort". You never guess
the class yourself: the API server computes it and stores it in
`.status.qosClass`.

## Step 1: see every pod with its QoS class

```bash
kubectl get pods -n project-odin \
  -o jsonpath='{range .items[*]}{.metadata.name} {.status.qosClass}{"\n"}{end}'
```

Expected: one line per pod, name and class side by side, e.g.

```
holy-api-1    Burstable
odin-worker   BestEffort
odin-cache    Guaranteed
...
```

This single command replaces describing every pod and reading its
Requests block by eye. The pods printing `BestEffort` are the answer;
now you only need to filter them into the file.

(The slow alternative, useful to know:
`kubectl -n project-odin describe pod | less -p Requests` and read
each pod's requests manually. It works but costs minutes.)

## Step 2: filter BestEffort names into the answer file

```bash
kubectl get pods -n project-odin \
  -o jsonpath='{range .items[*]}{.metadata.name} {.status.qosClass}{"\n"}{end}' \
  | awk '$2=="BestEffort"{print $1}' > /opt/course/2/pods-terminated-first.txt
```

Expected: no output; the file now contains only the names whose
second column was exactly `BestEffort`, one per line. Using awk on
the same jsonpath output means the file cannot drift from what you
saw in step 1.

## Step 3: sanity-check the file

```bash
cat /opt/course/2/pods-terminated-first.txt
```

Expected: just the BestEffort pod names, nothing else. Compare
against the step 1 listing: every BestEffort pod present, no
Burstable or Guaranteed name slipped in.

## Step 4: prove it

```bash
bash lab.sh verify
```

The grader checks the file contains exactly the BestEffort pods, one
name per line, and nothing more.

## What to remember for the exam

- Eviction order under node pressure: BestEffort first, then
  Burstable (sorted by usage above requests), Guaranteed last.
- Do not compute QoS by reading specs; the cluster already did it:
  `.status.qosClass` on every pod.
- The jsonpath range trick
  `{range .items[*]}{.metadata.name} {.status.qosClass}{"\n"}{end}`
  prints any two fields per pod; memorize the pattern, it adapts to
  many "write a list into a file" questions.
- "Terminated first when resources run out" is exam-speak for QoS
  eviction; it is not about priorityClass or PodDisruptionBudgets.
- Guaranteed requires requests == limits for EVERY container; one
  container missing a limit drops the whole pod to Burstable.
