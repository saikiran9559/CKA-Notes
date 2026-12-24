# Q7: Parallel Indexed Job

**Domain:** Workloads & Scheduling | **Weight:** 6% | **Time:** ~10 min
**Quick Reference:** [Indexed Job for Parallel Processing](https://kubernetes.io/docs/tasks/job/indexed-parallel-processing-static/) | [Jobs](https://kubernetes.io/docs/concepts/workloads/controllers/job/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Project Batch splits a dataset into 6 chunks; each chunk must be
processed by its own Pod that knows WHICH chunk it owns.

Create a Job `chunk-processor` in Namespace `project-batch`:

1. 6 completions, at most 2 Pods in parallel,
   `completionMode: Indexed`
2. Image `busybox:1.36`; each Pod runs
   `sh -c 'echo "processing chunk $JOB_COMPLETION_INDEX"; sleep 3'`
3. backoffLimit 3, and finished Jobs should clean themselves up
   after one hour (`ttlSecondsAfterFinished: 3600`)
4. Wait for all 6 completions, then write the LOG LINE of the Pod
   that processed chunk 4 into `/opt/course/7/chunk4.txt`

## Acceptance criteria

- [ ] Job spec: completions 6, parallelism 2, Indexed, backoffLimit 3, ttl 3600
- [ ] 6 succeeded completions
- [ ] `chunk4.txt` holds `processing chunk 4`

## Hints

<details><summary>Hint 1: what Indexed gives you</summary>
Docs "Indexed Job": every Pod gets `JOB_COMPLETION_INDEX` as env
(0..completions-1) and the annotation
batch.kubernetes.io/job-completion-index. NonIndexed Pods are all
identical; Indexed is the mode for per-chunk work.
</details>

<details><summary>Hint 2: finding chunk 4's pod</summary>
`k -n project-batch get pods -l batch.kubernetes.io/job-completion-index=4`
selects it directly, then `k logs` that pod. Completed pods stick
around until the TTL fires, so the logs are still there.
</details>
