# Q15 walkthrough: label and selector surgery at speed

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

This task is pure muscle memory: four imperative kubectl moves that
replace YAML editing entirely. Bulk-labeling via a selector changes
many pods in one command; a TRAILING MINUS on a label key removes
it; `kubectl annotate` works exactly like `kubectl label` but writes
annotations; and selectors come in two flavors that can be combined
in one `-l` string: equality-based (`env!=prod`) and set-based
(`tier in (frontend,backend)`). Labels drive selection and grouping;
annotations carry non-identifying metadata and can never be
selected on. On the exam these forms save minutes per question.

## Step 1: bulk-add env=prod to every frontend pod

```bash
kubectl -n project-meta label pods -l tier=frontend env=prod
```

Expected: `pod/fe-1 labeled` and `pod/fe-2 labeled`. One command,
whole selection: `-l tier=frontend` picks the targets, `env=prod` is
the label to add. No pod names typed, no YAML opened. This matters
for step 4 too: these pods now FAIL the `env!=prod` test.

## Step 2: remove the obsolete tier label from misc-1

```bash
kubectl -n project-meta label pod misc-1 tier-
```

Expected: `pod/misc-1 unlabeled`. The trailing minus after the KEY
(no value) deletes the label entirely. There is no "set to empty"
step involved; `tier-` removes the key itself, which is what "has NO
tier label" requires.

## Step 3: annotate be-1

```bash
kubectl -n project-meta annotate pod be-1 owner=team-blue
```

Expected: `pod/be-1 annotated`. Same syntax family as label, but the
data lands under `.metadata.annotations`. Read tasks carefully:
annotating when the task said label (or vice versa) fails grading
even though both commands succeed.

## Step 4: run the combined selector and capture the names

```bash
kubectl -n project-meta get pods \
  -l 'tier in (frontend,backend),env!=prod' \
  -o custom-columns=:metadata.name --no-headers \
  > /opt/course/15/selected.txt
cat /opt/course/15/selected.txt
```

Expected: only the backend pods (be-1, be-2). Reason it through:
`tier in (frontend,backend)` admits fe-1, fe-2, be-1, be-2; but
after step 1 both frontend pods carry env=prod, so `env!=prod`
removes them; misc-1 lost its tier label in step 2 and never
qualified. The single quotes are mandatory, otherwise the shell
mangles the parentheses and `!`. The custom-columns/no-headers combo
produces bare names, one per line, exactly the dictated file format.

## Step 5: eyeball the final label state

```bash
kubectl -n project-meta get pods --show-labels
```

Expected: fe-1/fe-2 with `env=prod,tier=frontend`, misc-1 without
any tier key, backend pods unchanged. A ten-second visual check
against all four acceptance criteria before grading.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: the prod labels, the removed tier label, the
annotation, and `selected.txt` with exactly the right names.

## What to remember for the exam

- Bulk edit via selector: `kubectl label pods -l <selector>
  key=value` hits every match in one command.
- Trailing minus removes: `kubectl label pod <p> key-` (same trick
  works for `annotate` and for `kubectl taint`).
- Set-based and equality selectors combine in one `-l` string,
  comma = AND: `'tier in (frontend,backend),env!=prod'`; always
  single-quote it in the shell.
- `-o custom-columns=:metadata.name --no-headers` (or `-o name`)
  gives clean name lists for answer files.
- Labels select, annotations describe; no selector ever matches an
  annotation.
