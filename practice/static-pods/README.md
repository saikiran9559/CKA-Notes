# Static pod troubleshooting scenarios

Four drills mapping the diagnostic ladder for "my static pod did
not come up": where to look depends on HOW FAR the pod got. Built
for the KillerCoda kubeadm 1-node playground (manifests live on
controlplane).

| # | Scenario | The rung it drills | Time |
|---|---|---|---|
| 01 | wrong-directory | pod absent, NO errors anywhere: file not in staticPodPath | 8 min |
| 02 | rejected-yaml | pod absent, reason ONLY in journalctl -u kubelet | 10 min |
| 03 | crashloop-command | pod visible: describe + logs -p, exit codes | 8 min |
| 04 | image-pull | pod visible: describe events, fix the tag | 6 min |

The ladder (also in cheatsheet):
pod visible in kubectl? describe + logs (03, 04).
Not visible? journalctl -u kubelet + check staticPodPath (01, 02).
kubectl itself dead? crictl ps -a / crictl logs.

Run order per scenario: `lab.sh setup` -> `question.md` (timed) ->
`lab.sh verify` (exit 0 = pass) -> `solution.sh` if stuck ->
`lab.sh cleanup`. Setups are idempotent.
