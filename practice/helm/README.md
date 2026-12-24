# Helm practice scenarios

Drills for the Helm lifecycle (CKA Cluster Architecture domain),
built for the KillerCoda kubeadm 1-node playground (any cluster with
internet egress works). All scenarios use the tiny podinfo chart so
installs are fast. 01-04 are build tasks; 05 is a planted fault to
diagnose.

Run order per scenario: `lab.sh setup` -> `question.md` (timed) ->
`lab.sh verify` (exit 0 = pass) -> `solution.sh` if stuck ->
`lab.sh cleanup`.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | repo-search-install | repo add/update, search --versions, install with --set | 8 min |
| 02 | upgrade-rollback | upgrade, history, rollback, revision model | 8 min |
| 03 | find-and-uninstall | helm list -A, uninstall the right release | 6 min |
| 04 | values-file-precedence | -f vs --set precedence, get values vs get values --all | 10 min |
| 05 | deployed-but-broken | deployed != healthy, get values as root cause, upgrade --reuse-values | 10 min |

helm.sh/docs is allowed in the real exam, so practice with it open.
Setups are idempotent; rerun to reset. Setup installs helm itself if
the playground lacks it.
