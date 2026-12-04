# CKA Notes

Study notes for the Certified Kubernetes Administrator exam, written
while preparing for it and shared so others can prepare with them.
Notes and command snippets are organized by exam domain; use the
checklists to track your own progress.

Exam: 2 hours, 15-20 hands-on tasks, 66% to pass, Kubernetes v1.35,
open book (official docs only; see
[exam-docs-navigation.md](exam-docs-navigation.md)).

## Why these notes

- Current for the post February 2025 exam: Gateway API, Helm,
  Kustomize, CRDs/operators are in; retired material (Weave, v2
  etcdctl, `ETCDCTL_API=3`) is explicitly called out as obsolete so
  you do not learn 2019 habits from old courses.
- Built for exam speed, not theory: notes carry the Ctrl+F keyword
  that jumps to the right command on the docs page (for example
  "snapshot save" on the etcd page), the verified docs URL, and the
  imperative kubectl one-liner.
- Facts are verified, not copied: allowed exam resources checked
  against the Linux Foundation policy, every docs path tested against
  the live site.
- Honest about sources: a watch/skip triage of the popular KodeKloud
  course ([course-plan.md](course-plan.md)), checked against the
  site's 2025-updated lesson list, tells experienced users which
  videos to skip, which "(2025 Updates)" lessons are mandatory, and
  where the course's companion GitHub repo silently lags behind.
- Written after doing, not while watching: commands come with the
  context that trips people in practice (TLS flags for etcdctl, where
  static pod manifests live), logged in real debugging write-ups.
- Memory hooks over prose: the whole control plane mapped onto one
  harbor metaphor (apiserver = the control tower, etcd = the logbook,
  kubelet = the ship's captain) so the architecture sticks without
  rereading.

## Layout

One folder per exam domain, ordered by weight. Each folder's README
holds the topic checklist from the current (post February 2025)
curriculum; each topic gets its own numbered `.md` file next to it
once there are notes for it (`01-`, `02-`, ... = suggested reading
order inside the folder), linked from the checklist.

| Folder | Domain | Weight |
|---|---|---|
| `01-troubleshooting/` | Troubleshooting | 30% |
| `02-cluster-architecture/` | Cluster Architecture, Installation & Configuration | 25% |
| `03-services-networking/` | Services & Networking | 20% |
| `04-workloads-scheduling/` | Workloads & Scheduling | 15% |
| `05-storage/` | Storage | 10% |

`cheatsheet.md` collects the imperative commands and aliases to drill
until they are muscle memory. `exam-docs-navigation.md` covers which
documentation sites are allowed during the exam and how to find things
in them fast. `reading-manifests.md` is the decoder for any kind's
YAML: the universal skeleton, the three spec patterns, and the
60-second method for reading a docs example. `vim-for-the-exam.md` is the ~20 vim motions that make
YAML editing fast, including paste mode. `course-plan.md` is a
watch/skip triage of the KodeKloud course modules.

## Conventions

- Notes are written after doing the thing on a cluster, not while
  watching a video. If there is no command output to paste, it was not
  practiced yet.
- Mark each checklist item: `[ ]` not started, `[~]` revised,
  `[x]` practiced hands-on.
- Scenarios that took real debugging get a short write-up in
  `01-troubleshooting/02-scenarios.md`; they make good blog material.
- When a note documents a config field or flag, it also states the
  DEFAULT used when the field is omitted; defaults are what exam
  questions probe, and knowing them is what lets you skip typing
  fields.
