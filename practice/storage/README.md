# Storage practice scenarios

Self-contained drills for the Storage domain (10%), built for the
KillerCoda `kubernetes-kubeadm-1node` playground (any kubeadm
cluster with the local-path StorageClass works).

How to run one scenario:

1. Open the playground, clone/copy this folder onto controlplane.
2. `bash <scenario>/lab.sh setup` and wait for "Environment ready".
3. Read `<scenario>/question.md`, start a timer, do the task.
4. `bash <scenario>/lab.sh verify` grades you: every line pass/fail,
   exit code 0 = all green.
5. `bash <scenario>/lab.sh cleanup` removes everything the scenario
   created (objects, namespaces, node directories; 03 also restores
   local-path as the default class) so the next drill starts clean.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | static-pv-pvc | build the full PV -> PVC -> pod chain by hand | 10 min |
| 02 | pvc-pending-fix | diagnose and fix a Pending PVC (binding rules) | 10 min |
| 03 | default-storageclass | create a StorageClass, switch the default | 10 min |
| 04 | shared-volume-sidecar | emptyDir shared between containers | 8 min |
| 05 | released-pv-rebind | free a Released Retain PV for a new claim | 10 min |
| 06 | local-pv-nodeaffinity | local PV pinned to a node steers the pod | 12 min |

Each scenario also ships a `solution.sh`: the full worked answer,
runnable end to end (lab.sh setup -> solution.sh -> lab.sh verify goes
green). Only open it AFTER your own attempt + verify run; the
comments inside carry the diagnosis path and the traps, not just
the commands.

Rules of the game: no peeking at the verifier or solution.sh before
finishing, kubernetes.io docs allowed, notes not. Setup scripts are
idempotent; rerun them to reset a scenario.
