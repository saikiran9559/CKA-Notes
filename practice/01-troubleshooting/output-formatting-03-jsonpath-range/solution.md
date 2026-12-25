# Scenario 03 walkthrough: jsonpath range loops

`solution.sh` runs the fix end to end; this file explains each step
and WHY each jsonpath shape produces exactly the dictated bytes.

## The mental model first

Three jsonpath shapes cover every killer.sh-style formatting
question: the RANGE LOOP for "one formatted line per object", the
nested wildcard for "all values of a sub-list inside each object",
and the FILTER expression for "only objects where field == value".
Inside a range loop, every chunk is either a field (relative to the
current item) or a LITERAL in its own `{"..."}` block; separators
and newlines never appear by magic, you type them. The two classic
breaks are forgetting `{end}` (hard error) and forgetting `{"\n"}`
(everything lands on one line).

## Step 1: the range loop for name + qosClass

```bash
kubectl get po -n audit -o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.qosClass}{"\n"}{end}' > /root/qos.txt
```

Expected: 4 lines like `alpha Guaranteed`. Anatomy, chunk by chunk:
`{range .items[*]}` opens the loop over the pod list,
`{.metadata.name}` is a field RELATIVE to the current pod,
`{" "}` is the literal single space the task dictated,
`{.status.qosClass}` the second field, `{"\n"}` the per-item
newline, `{end}` closes the loop. qosClass is DERIVED by
Kubernetes, you never set it: requests=limits on every container
means Guaranteed, some requests/limits means Burstable, none means
BestEffort.

## Step 2: same loop, all images per pod

```bash
kubectl get po -n audit -o jsonpath='{range .items[*]}{.metadata.name}{": "}{.spec.containers[*].image}{"\n"}{end}' > /root/pod-images.txt
```

Expected: 4 lines like `alpha: nginx:1.25`, and the multi-container
pod shows BOTH images space-separated on its line. Two details
carry the points: the literal is `{": "}` because the format
dictated colon-space, and `containers[*]` INSIDE the range emits
every image of the current pod, joined with single spaces
automatically, exactly the format the task asked for. No awk
needed.

## Step 3: the filter expression for Burstable pods

```bash
kubectl get po -n audit -o jsonpath='{.items[?(@.status.qosClass=="Burstable")].metadata.name}' > /root/burstable.txt
echo >> /root/burstable.txt
```

Expected: the Burstable pod name(s). The filter `?(@...)` selects
items where the predicate holds; `@` means "the current item".
The quoting trap: the comparison value needs its own double quotes
INSIDE the expression, so single-quote the whole jsonpath and the
inner `"Burstable"` survives the shell untouched. With double
quotes outside you would escape as `\"Burstable\"`; both work,
drill one. The trailing `echo` matters because jsonpath emits NO
final newline and the grader reads bytes.

## Step 4: eyeball, then prove it

```bash
for f in qos pod-images burstable; do echo "--- $f.txt"; cat /root/$f.txt; done
bash lab.sh verify
```

Cat each file and count lines against the pod count; a missing
`{"\n"}` shows up immediately as a one-line blob. The verify run
should come back all green.

## What to remember for the exam

- Range loop skeleton, memorized cold:
  `{range .items[*]}{.field}{" "}{.field2}{"\n"}{end}`. Literals
  live in their own `{"..."}` chunks.
- Forgetting `{end}` errors out loudly; forgetting `{"\n"}` fails
  silently with one giant line. Check the output, not the command.
- `containers[*]` inside a range walks the current pod's
  containers; nested wildcards are how multi-image lines happen.
- Filter shape: `{.items[?(@.status.qosClass=="Burstable")].metadata.name}`,
  single quotes outside, double quotes inside.
- jsonpath never emits a trailing newline; append `echo >> file`
  when a grader compares whole files.
- qosClass is derived, not set: all requests=limits is Guaranteed,
  partial is Burstable, none is BestEffort. It doubles as a quiz
  question on its own.
