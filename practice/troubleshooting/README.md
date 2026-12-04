# Troubleshooting practice scenarios

Drills for the Troubleshooting domain (30%, the biggest), built for
the KillerCoda kubeadm playgrounds. Scenario 03 needs the 2-node
playground; the rest run on either.

Per scenario: `lab.sh setup` (plants and PROVES the fault) ->
`question.md` (timed task) -> `lab.sh verify` (grades, exit 0 = green)
-> `solution.sh` (worked answer with the diagnosis path) ->
`lab.sh cleanup` (full reset, restores anything it broke).

| # | Scenario | Bucket | Time |
|---|---|---|---|
| 01 | app-service-chain | application failure (svc -> pod) | 10 min |
| 02 | broken-scheduler | control plane failure | 12 min |
| 03 | kubelet-config-broken | worker node NotReady (2-node!) | 12 min |
| 04 | dns-down | networking / CoreDNS | 10 min |
| 05 | log-hunt | container output streams | 8 min |

Rules: no peeking at the verifier or solution.sh before your attempt,
kubernetes.io docs allowed, notes not. Setups are idempotent.
WARNING: 02 and 03 deliberately break cluster components; run
"bash lab.sh cleanup" (which restores from backups) before other work.
