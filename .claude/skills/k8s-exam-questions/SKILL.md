---
name: k8s-exam-questions
description: >
  Generate graded Kubernetes certification practice scenarios (CKA/CKAD/CKS
  style) as self-contained folders with question.md, setup.sh, verify.sh,
  solution.sh, and cleanup.sh, following this repo's practice/ conventions.
  Use this skill whenever the user asks to create practice questions, drills,
  scenarios, labs, or mock exam tasks for Kubernetes topics (storage, RBAC,
  networking, troubleshooting, scheduling, etcd, upgrades, ...), asks to "add
  questions for X", "create a scenario for Y", or wants exam-style exercises
  for a KillerCoda/kubeadm playground, even if they do not say the word
  "question". ALWAYS ask for the topic/domain first if not given.
---

# Kubernetes exam practice question generator

Produce scenario folders under `practice/<domain>/` that a student runs
on a KillerCoda kubeadm playground: setup plants a situation, the student
solves it against the clock, verify grades it, solution teaches it,
cleanup resets it.

## Step 0: interview before generating

If the user's request does not already say so, ask (one compact question,
use the AskUserQuestion tool where available):

1. **Domain/topic** (required): e.g. storage, RBAC, NetworkPolicy, etcd
   backup, node troubleshooting, upgrades. Never guess this.
2. **How many scenarios** (default 2).
3. **Build vs break mix**: "build" = create objects to spec; "break" =
   planted fault to diagnose. Troubleshooting domains want mostly break;
   config domains want a mix. Default: half and half.
4. **Playground**: 1-node or 2-node (`kubernetes-kubeadm-1node` /
   `-2nodes`). Scenarios touching workers/ssh need 2-node; say so in
   question.md.

Then, before writing anything, read 1-2 existing scenarios in
`practice/` (e.g. `practice/storage/02-pvc-pending-fix/`,
`practice/troubleshooting/02-broken-scheduler/`) so new ones match, and
check existing folders plus `~/Documents/personal/cka-practice-questions/`
to avoid duplicating a scenario that already exists. Also check the
domain's notes folder (`0N-<domain>/`) for the traps worth testing; good
scenarios test ONE diagnostic fork or one build skill each.

## File contract (3 files per scenario + README row)

```
practice/<domain>/NN-<slug>/
├── question.md    # the exam task
├── lab.sh         # ONE runner, three modes (see below)
└── solution.sh    # runnable worked answer, comments carry the diagnosis path
```

lab.sh structure: three functions + a dispatcher, invoked as
`bash lab.sh setup|verify|cleanup`:

```bash
#!/usr/bin/env bash
# <domain>/NN-<slug> - combined lab runner
# Usage: bash lab.sh setup|verify|cleanup
do_setup() { ... }    # plants the situation, PROVES it, prints "Environment ready"
do_verify() { ... }   # grades: per-check ✅/❌ with got/want, exit 0 = pass
do_cleanup() { ... }  # tolerant full reset, restores anything setup broke
case "${1:-}" in
  setup) do_setup ;; verify) do_verify ;; cleanup) do_cleanup ;;
  *) echo "Usage: bash $0 {setup|verify|cleanup}"; exit 2 ;;
esac
```

The authoring rules below describe the three modes (written as
setup.sh/verify.sh/cleanup.sh historically; they are now the three
functions of lab.sh, rules unchanged). question.md's setup block
says `bash lab.sh setup`; solution.sh ends with
`echo "done; run: bash lab.sh verify"`.

Number NN continues the domain folder's sequence. After creating
scenarios: `chmod +x` lab.sh and solution.sh, `bash -n` each, and add
a row to the domain's `practice/<domain>/README.md` table (create the
README from an existing domain's if the folder is new).

## question.md template

```markdown
# Scenario NN: <symptom-first title>

**Domain:** <domain> | **Difficulty:** Easy|Medium|Hard | **Time:** ~N min
[**Playground:** 2-node REQUIRED   <- only when true]

## Setup
```bash
bash setup.sh
```
Wait for: `<the exact ready line setup prints>`

## Task
<story with exact object names, namespaces, images, paths. Dictate
names precisely; verify.sh and real exams grade by exact name.>
<constraints: what must NOT be touched, so the intended lesson cannot
be bypassed>

## Acceptance criteria
- [ ] <one line per thing verify.sh checks>

## Hints
<details><summary>Hint 1: <where to look></summary>...</details>
<details><summary>Hint 2: <the mechanism></summary>...</details>
```

Hints go from "where to look" to "the fix" without ever being the full
answer; the full answer lives in solution.sh.

## Authoring rules (each one exists because it bit us)

**setup.sh** (`set -euo pipefail`):
- Idempotent: delete/restore everything a previous run created BEFORE
  creating, so rerun = reset. Use `--ignore-not-found`.
- PROVE the fault before declaring ready: after planting a break, check
  the symptom actually shows (pvc Pending, node NotReady, lookup fails)
  and `exit 1` loudly if not. Silent no-fault setups make students debug
  healthy clusters.
- No `kubectl wait` on resources that may not exist yet; it errors
  instead of polling. Use `kubectl rollout status` for workloads, or
  create-then-wait in the same script where the object certainly exists.
- Faults must fail on ANY network: never rely on "unroutable" IPs
  (sandboxes intercept traffic; 1.2.3.4 answers DNS on some networks).
  Break locally: loopback ports nobody listens on, typo'd file paths,
  wrong label strings, scaled-to-zero.
- Breaking cluster components: back up the pristine file first
  (`/tmp/<name>.orig`), restore it at the top of setup for reruns.
- Images: only ones that exist today (busybox:1.36, nginx:1.27+;
  bitnami/* versioned tags are dead, use bitnamilegacy/* if needed).
- DNS checks in scripts query FULL FQDNs only
  (kubernetes.default.svc.cluster.local, never kubernetes.default):
  busybox's nslookup does not walk resolv.conf search domains, so
  short names return NXDOMAIN on healthy clusters. A scenario whose
  POINT is short names/search domains must use
  registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3 as the client.

**verify.sh** (no `set -e`; count PASS/FAIL, exit by FAIL):
- Per-check output `✅/❌ <description> (got: 'X', want: 'Y')`, summary
  line, exit 0 only when all pass. Use the helper block from any
  existing verify.sh (ok/bad/check/jp).
- Check through the API or `kubectl exec`/`logs` wherever possible.
  Touch a node filesystem only after resolving the pod's
  `.spec.nodeName`, then hostname-vs-ssh. hostPath data lives on the
  node the POD ran on, not where the script runs.
- Grade the LESSON, not just the end state: if the task says "do not
  recreate the PV", record its UID at setup and compare; if the point
  is scheduler-driven placement, fail on a nodeSelector shortcut.
- Grade dictated names/fields exactly.
- Never select Helm-chart-created resources by guessed labels; charts
  template label VALUES unpredictably (podinfo puts the release
  fullname in app.kubernetes.io/name). Query by deterministic name
  (`<release>-<chart>`) or through helm itself (list/get values).

**solution.sh** (`set -euo pipefail`, runnable end to end):
- Top comment block = the diagnosis path (which commands, what their
  output shows, how it narrows). The commands alone teach nothing.
- Comment the traps at the exact line (ordering constraints, why a
  field matters). Where YAML comes from a docs page, name the search
  term, since that is what works in the exam.

**cleanup.sh** (tolerant: `set -u`, `|| true` everywhere):
- Delete in dependency order: pods, then PVCs, then PVs, then
  namespaces. Restore component backups and any cluster state changed
  (default StorageClass, replica counts). Remove node files on ALL
  nodes and any /tmp markers.

**Across files**: a marker file in /tmp (`/tmp/.<scenario>-<fact>`)
passes facts from setup to verify (target node, original UID). Never
use em dashes in any generated text.

## Quality bar

A scenario is done when: setup -> solution -> verify passes all green
on a fresh playground; setup -> verify (no solution) fails at least one
check; question.md alone (without reading the scripts) is enough to
solve it; and the verifier cannot be satisfied by bypassing the
intended lesson.
