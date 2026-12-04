# Gateway API practice scenarios

Build-type drills for the Gateway API (Services & Networking, a
post-2025 exam topic). Built for any KillerCoda kubeadm playground
with internet (setup installs the Gateway API CRDs, pinned to
v1.3.0 standard channel).

No controller is installed, so Gateways never become Programmed and
no traffic actually flows; that is fine. These drills grade the
RESOURCES, which is what the CKA asks for too (the exam cluster has
the CRDs; whether routes get programmed is not your problem there
either).

Run order per scenario: `lab.sh setup` -> `question.md` (timed) ->
`lab.sh verify` (exit 0 = pass) -> `solution.sh` if stuck ->
`lab.sh cleanup`.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | gateway-and-route | GatewayClass -> Gateway -> HTTPRoute chain | 12 min |
| 02 | traffic-split | weighted backendRefs (canary) + path match | 10 min |

Docs allowed in the exam: kubernetes.io Concepts > Services > Gateway
(search "gateway"). The gateway-api.sigs.k8s.io site is NOT on the
allowed list; practice from the kubernetes.io page only.
