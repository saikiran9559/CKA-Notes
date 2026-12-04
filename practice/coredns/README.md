# CoreDNS practice scenarios

Drills for operating CoreDNS itself (Services & Networking):
backing up and editing the Corefile ConfigMap, restarting cleanly,
and adding a custom DNS domain. Built for any KillerCoda kubeadm
playground.

Run order per scenario: `lab.sh setup` -> `question.md` (timed) ->
`lab.sh verify` (exit 0 = pass) -> `solution.sh` if stuck ->
`lab.sh cleanup`.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | backup-and-log | back up the ConfigMap, enable query logging | 10 min |
| 02 | custom-domain | SERVICE.NS.custom-domain via rewrite plugin | 12 min |

IMPORTANT: both scenarios modify the LIVE cluster DNS. Run
"bash lab.sh cleanup" when done (it restores the pristine Corefile that setup
saved); and run 01's cleanup before starting 02, or the saved
"pristine" state of 02 will include 01's change.
