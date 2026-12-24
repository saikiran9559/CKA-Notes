# Scenario 01: Four answer files, exact formats

**Domain:** output-formatting | **Difficulty:** Medium | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `query` contains several pods. Produce these four files,
formats exactly as dictated (graded byte-for-byte):

1. `/root/web-pods.txt`: the names of all pods with label
   `tier=web`, one BARE name per line. No headers, no `pod/`
   prefix.
2. `/root/images.txt`: a table of ALL pods in the namespace with
   exactly two columns, headers `NAME` and `IMAGE` (the first
   container's image).
3. `/root/os.txt`: the `osImage` of every node, extracted with
   jsonpath from the node objects.
4. `/root/oldest.txt`: the single BARE name of the OLDEST pod in
   the namespace (by creation time).

Constraint: use kubectl output flags for the heavy lifting; piping
to `head`/`tail`/`awk` is allowed, hand-typing object names into
the files is cheating yourself.

## Acceptance criteria

- [ ] web-pods.txt: exactly the tier=web pod names, bare, no extras
- [ ] images.txt: header row NAME IMAGE, one row per pod, right images
- [ ] os.txt: matches the nodes' real osImage values
- [ ] oldest.txt: exactly the oldest pod's name

## Hints

<details><summary>Hint 1: file 1</summary>
`-o name` gives pod/<name>; the task says BARE. Either strip the
prefix or go `-o custom-columns=:metadata.name --no-headers` with
the `-l` filter. Both work; know both.
</details>

<details><summary>Hint 2: files 2-4</summary>
2: `-o custom-columns="NAME:.metadata.name,IMAGE:.spec.containers[0].image"`
(headers come free from the column names).
3: `-o jsonpath='{.items[*].status.nodeInfo.osImage}'`.
4: `--sort-by=.metadata.creationTimestamp` sorts OLDEST FIRST;
combine with `-o name`/custom-columns and `head -1`, then strip.
</details>
