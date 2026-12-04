# Scenario 03: jsonpath range loops (killer.sh style)

**Domain:** output-formatting | **Difficulty:** Hard | **Time:** ~12 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `audit` contains four pods. Produce three files USING
JSONPATH ONLY (no custom-columns for 1 and 2; that is the drill;
piping to sort/grep is fine):

1. `/root/qos.txt`: one line per pod, format exactly
   `<pod-name> <qosClass>` (single space), e.g.
   `alpha Guaranteed`. Use a `{range .items[*]}...{end}` loop.
2. `/root/pod-images.txt`: one line per pod, format exactly
   `<pod-name>: <image> [<image2> ...]` (colon-space after the
   name; multiple images space-separated, as jsonpath emits them).
3. `/root/burstable.txt`: the name(s) of pods whose
   `status.qosClass` is `Burstable`, via a jsonpath FILTER
   expression `?(@...)`, one per line.

## Acceptance criteria

- [ ] qos.txt: 4 lines, exact `name qosClass` format
- [ ] pod-images.txt: 4 lines, exact format, multi-container pod
      shows BOTH its images
- [ ] burstable.txt: exactly the Burstable pod name(s)

## Hints

<details><summary>Hint 1: the range skeleton</summary>
`-o jsonpath='{range .items[*]}{.metadata.name}{" "}{.status.qosClass}{"\n"}{end}'`
Literal text (spaces, ": ", newlines) goes in its own {"..."}
chunk between field chunks. Forgetting {end} or the {"\n"} are the
two classic breaks.
</details>

<details><summary>Hint 2: the filter</summary>
`{.items[?(@.status.qosClass=="Burstable")].metadata.name}`
Quoting trap: the comparison needs its own quotes inside the outer
ones; use double quotes outside and escape, or single-quote the
whole expression and use double inside... test it, do not trust
memory.
</details>

<details><summary>Hint 3: where qosClass comes from</summary>
You do not set it; Kubernetes derives it: requests=limits on every
container = Guaranteed, some requests/limits = Burstable, none =
BestEffort. Reading it is the point; it is also a quiz topic by
itself.
</details>
