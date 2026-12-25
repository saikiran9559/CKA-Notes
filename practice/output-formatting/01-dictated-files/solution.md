# Scenario 01 walkthrough: four answer files, exact formats

`solution.sh` runs the fix end to end; this file explains each step
and WHY each output flag is the right tool for the dictated format.

## The mental model first

The grader reads your files byte for byte, so the real task is
"which kubectl output flag produces EXACTLY this shape with zero
editing". Four shapes cover almost every exam question of this
type: bare names (custom-columns with an empty header plus
`--no-headers`), a headed table (custom-columns, where the header
text is literally what you type as the column name), a raw field
dump (jsonpath over `.items[*]`), and "the oldest/newest X"
(`--sort-by` plus `head`/`tail`). Pick the flag that already emits
the format; do not fight `-o name` output with sed when a better
flag exists.

## Step 1: bare pod names filtered by label

```bash
kubectl get po -n query -l tier=web \
  -o custom-columns=:metadata.name --no-headers > /root/web-pods.txt
```

Expected: one bare pod name per line, nothing else. The empty
header (`:metadata.name`, nothing before the colon) plus
`--no-headers` kills both the header row and the `pod/` prefix in
one move. The alternative `-o name` would print `pod/<name>` and
need `| cut -d/ -f2`; know both, use the one with fewer moving
parts.

## Step 2: a two-column table with exact headers

```bash
kubectl get po -n query \
  -o custom-columns="NAME:.metadata.name,IMAGE:.spec.containers[0].image" > /root/images.txt
```

Expected: a `NAME  IMAGE` header row, then one row per pod. The
trick to internalize: the headers ARE the column names you type,
emitted verbatim. The task dictated `NAME` and `IMAGE`, so you
type `NAME:` and `IMAGE:` and the format is done. The image path
is `.spec.containers[0].image` because the task asked for the
FIRST container's image.

## Step 3: a node field via jsonpath

```bash
kubectl get no -o jsonpath='{.items[*].status.nodeInfo.osImage}' > /root/os.txt
```

Expected: the osImage string of every node, space-separated on one
line. `kubectl get no` returns a LIST object, so every path must
start with `.items[*]` to walk the nodes; forgetting `items` is
the most common jsonpath error. `osImage` lives under
`.status.nodeInfo`, the same subtree as kubeletVersion and
osImage's siblings, worth remembering as a family.

## Step 4: the oldest pod by creation time

```bash
kubectl get po -n query --sort-by=.metadata.creationTimestamp \
  -o custom-columns=:metadata.name --no-headers | head -1 > /root/oldest.txt
```

Expected: a single bare pod name. `--sort-by` orders OLDEST FIRST
(ascending timestamps), so `head -1` is the oldest and `tail -1`
would be the NEWEST, the classic off-by-direction mistake. Reusing
the empty-header custom-columns trick from step 1 means the output
is already bare, so `head -1` is the only pipe needed.

## Step 5: eyeball, then prove it

```bash
for f in web-pods images os oldest; do echo "--- $f.txt"; cat /root/$f.txt; done
bash lab.sh verify
```

Always `cat` the answer files before moving on; a stray header row
or a `pod/` prefix is instantly visible and costs seconds to fix
now versus the whole question's points later. The verify run should
come back all green.

## What to remember for the exam

- Bare names: `-o custom-columns=:metadata.name --no-headers`. The
  empty header before the colon is the whole trick.
- custom-columns headers are emitted verbatim; when the task
  dictates header text, type it as the column name and the format
  is solved.
- Any `kubectl get` of multiple objects is a List: jsonpath paths
  start with `.items[*]`.
- `--sort-by=.metadata.creationTimestamp` sorts oldest FIRST;
  `head -1` = oldest, `tail -1` = newest. Say it out loud before
  writing the file.
- Hand-typing names into answer files is how you fail changed-state
  graders; let kubectl produce the bytes and only pipe to
  head/tail/cut.
