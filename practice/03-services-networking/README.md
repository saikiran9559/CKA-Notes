# Services and Networking (20%)

Copies of every practice question in this CKA domain, gathered from the
topic folders, retake drills, and mock exams under `practice/`. The
originals stay where they were; the mock exam `grade.sh` scripts still
grade the originals, not these copies.

Each folder is self-contained: `bash lab.sh setup`, solve it, then
`bash lab.sh verify` and `bash lab.sh cleanup`.

| Question | Title | Source |
|---|---|---|
| [cluster-networking-01-dns-records](cluster-networking-01-dns-records/question.md) | Scenario 01: DNS record shapes, into answer files | `../cluster-networking/01-dns-records` |
| [cluster-networking-02-service-datapath](cluster-networking-02-service-datapath/question.md) | Scenario 02: Who makes Services work here, and prove it | `../cluster-networking/02-service-datapath` |
| [cluster-networking-03-pod-dns-policy](cluster-networking-03-pod-dns-policy/question.md) | Scenario 03: One pod cannot resolve services; the rest can | `../cluster-networking/03-pod-dns-policy` |
| [cluster-networking-04-short-names](cluster-networking-04-short-names/question.md) | Scenario 04: Make the bare name "db" resolve across namespaces | `../cluster-networking/04-short-names` |
| [coredns-01-backup-and-log](coredns-01-backup-and-log/question.md) | Scenario 01: Back up the Corefile, then turn on query logging | `../coredns/01-backup-and-log` |
| [coredns-02-custom-domain](coredns-02-custom-domain/question.md) | Scenario 02: Resolve SERVICE.NAMESPACE.custom-domain | `../coredns/02-custom-domain` |
| [gateway-api-01-gateway-and-route](gateway-api-01-gateway-and-route/question.md) | Scenario 01: Expose an app through Gateway + HTTPRoute | `../gateway-api/01-gateway-and-route` |
| [gateway-api-02-traffic-split](gateway-api-02-traffic-split/question.md) | Scenario 02: Canary traffic split with HTTPRoute | `../gateway-api/02-traffic-split` |
| [mock-exam-a-q03-gateway-api-migration](mock-exam-a-q03-gateway-api-migration/question.md) | Q3: Migrate an Ingress to Gateway API | `../mock-exam-a/q03-gateway-api-migration` |
| [mock-exam-a-q09-networkpolicy-egress](mock-exam-a-q09-networkpolicy-egress/question.md) | Q9: NetworkPolicy after a security incident | `../mock-exam-a/q09-networkpolicy-egress` |
| [mock-exam-a-q15-coredns-custom-domain](mock-exam-a-q15-coredns-custom-domain/question.md) | Q15: CoreDNS custom domain | `../mock-exam-a/q15-coredns-custom-domain` |
| [mock-exam-b-q05-httproute-canary](mock-exam-b-q05-httproute-canary/question.md) | Q5: Canary release with HTTPRoute weights | `../mock-exam-b/q05-httproute-canary` |
| [mock-exam-b-q14-ingress-tls](mock-exam-b-q14-ingress-tls/question.md) | Q14: Ingress with TLS | `../mock-exam-b/q14-ingress-tls` |
| [mock-exam-b-q16-service-fix-externalname](mock-exam-b-q16-service-fix-externalname/question.md) | Q16: Service without endpoints, plus an ExternalName bridge | `../mock-exam-b/q16-service-fix-externalname` |
| [mock-exam-c-q09-np-default-deny](mock-exam-c-q09-np-default-deny/question.md) | Q9: Default-deny ingress, then open a corridor between namespaces | `../mock-exam-c/q09-np-default-deny` |
| [mock-exam-c-q10-kube-proxy-iptables](mock-exam-c-q10-kube-proxy-iptables/question.md) | Q10: What kube-proxy actually programs | `../mock-exam-c/q10-kube-proxy-iptables` |
| [mock-exam-c-q11-pod-dns-config](mock-exam-c-q11-pod-dns-config/question.md) | Q11: A Pod with hand-built DNS | `../mock-exam-c/q11-pod-dns-config` |
| [mock-exam-d-q05-gateway-tls](mock-exam-d-q05-gateway-tls/question.md) | Q5: Gateway API with TLS termination and HTTP redirect | `../mock-exam-d/q05-gateway-tls` |
| [mock-exam-d-q06-nodeport-local-traffic](mock-exam-d-q06-nodeport-local-traffic/question.md) | Q6: NodePort that only answers where the Pod lives | `../mock-exam-d/q06-nodeport-local-traffic` |
| [retake-drills-11-referencegrant-cross-ns](retake-drills-11-referencegrant-cross-ns/question.md) | Drill 11: HTTPRoute to a backend in ANOTHER namespace | `../retake-drills/11-referencegrant-cross-ns` |
| [retake-drills-12-ingress-multihost](retake-drills-12-ingress-multihost/question.md) | Drill 12: One Ingress, two hosts, three path rules | `../retake-drills/12-ingress-multihost` |
| [retake-drills-13-kube-proxy-down](retake-drills-13-kube-proxy-down/question.md) | Drill 13: Pods fine, Services dead | `../retake-drills/13-kube-proxy-down` |
| [retake-drills-14-ingress-to-gateway-tls](retake-drills-14-ingress-to-gateway-tls/question.md) | Drill 14: Convert an Ingress WITH TLS to Gateway + HTTPRoute | `../retake-drills/14-ingress-to-gateway-tls` |
| [retake-drills-2-05-netpol-and-vs-or](retake-drills-2-05-netpol-and-vs-or/question.md) | Drill 2-5: One list item or two: the NetworkPolicy AND/OR trap | `../retake-drills-2/05-netpol-and-vs-or` |
| [retake-drills-2-06-gateway-allowedroutes](retake-drills-2-06-gateway-allowedroutes/question.md) | Drill 2-6: The route the Gateway refuses to adopt | `../retake-drills-2/06-gateway-allowedroutes` |
| [retake-drills-3-05-service-without-selector](retake-drills-3-05-service-without-selector/question.md) | Drill 3-5: A Service with no selector (and why it still works) | `../retake-drills-3/05-service-without-selector` |
| [retake-drills-3-06-httproute-headers](retake-drills-3-06-httproute-headers/question.md) | Drill 3-6: Canary by header, not by weight | `../retake-drills-3/06-httproute-headers` |
