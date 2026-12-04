# Helm practice scenarios

Small build-type drills for the Helm lifecycle (CKA Cluster
Architecture domain), built for the KillerCoda kubeadm 1-node
playground (any cluster with internet egress works). All three use
the tiny podinfo chart so installs are fast.

Run order per scenario: `lab.sh setup` -> `question.md` (timed) ->
`lab.sh verify` (exit 0 = pass) -> `solution.sh` if stuck ->
`lab.sh cleanup`.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | repo-search-install | repo add/update, search --versions, install with --set | 8 min |
| 02 | upgrade-rollback | upgrade, history, rollback, revision model | 8 min |
| 03 | find-and-uninstall | helm list -A, uninstall the right release | 6 min |

helm.sh/docs is allowed in the real exam, so practice with it open.
Setups are idempotent; rerun to reset. Setup installs helm itself if
the playground lacks it.
