# CKA Notes

Study notes for the Certified Kubernetes Administrator exam, written
while preparing for it and shared so others can prepare with them.
Notes and command snippets are organized by exam domain; use the
checklists to track your own progress.

Exam: 2 hours, 15-20 hands-on tasks, 66% to pass, Kubernetes v1.35,
open book (kubernetes.io docs only).

## Layout

One folder per exam domain, ordered by weight. Each file starts with a
topic checklist from the current (post February 2025) curriculum and
fills up with notes and commands as topics get revised.

| Folder | Domain | Weight |
|---|---|---|
| `01-troubleshooting/` | Troubleshooting | 30% |
| `02-cluster-architecture/` | Cluster Architecture, Installation & Configuration | 25% |
| `03-services-networking/` | Services & Networking | 20% |
| `04-workloads-scheduling/` | Workloads & Scheduling | 15% |
| `05-storage/` | Storage | 10% |

`cheatsheet.md` collects the imperative commands and aliases to drill
until they are muscle memory.

## Conventions

- Notes are written after doing the thing on a cluster, not while
  watching a video. If there is no command output to paste, it was not
  practiced yet.
- Mark each checklist item: `[ ]` not started, `[~]` revised,
  `[x]` practiced hands-on.
- Scenarios that took real debugging get a short write-up in
  `01-troubleshooting/scenarios.md`; they make good blog material.
