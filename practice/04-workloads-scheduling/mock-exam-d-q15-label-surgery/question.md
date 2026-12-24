# Q15: Label and selector surgery at speed

**Domain:** Workloads & Scheduling | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Labels and Selectors](https://kubernetes.io/docs/concepts/overview/working-with-objects/labels/) | [kubectl Quick Reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `project-meta` holds six Pods with mixed labels. Clean
them up with IMPERATIVE kubectl commands (no YAML editing):

1. Add label `env=prod` to ALL Pods currently labeled
   `tier=frontend` using a single selector-based command
2. Pod `misc-1` carries the obsolete label `tier=deprecated`;
   remove its `tier` label entirely
3. Annotate Pod `be-1` with `owner=team-blue`
4. Write the names of all Pods matching the selector
   `tier in (frontend,backend),env!=prod` into
   `/opt/course/15/selected.txt` (one per line)

## Acceptance criteria

- [ ] fe-1 and fe-2 carry env=prod
- [ ] misc-1 has NO tier label
- [ ] be-1 annotated owner=team-blue
- [ ] `selected.txt` holds exactly the right pod names

## Hints

<details><summary>Hint 1: the selector forms</summary>
`k label pods -l tier=frontend env=prod -n project-meta` labels a
whole selection at once; `k label pod misc-1 tier- -n project-meta`
(trailing minus) removes; `k annotate pod be-1 owner=team-blue`.
</details>

<details><summary>Hint 2: set-based selectors</summary>
`k get pods -n project-meta -l 'tier in (frontend,backend),env!=prod' -o name`
combines a set-based term with an inequality; after step 1 the
frontend pods have env=prod, so only the backend pods remain in
that result.
</details>
