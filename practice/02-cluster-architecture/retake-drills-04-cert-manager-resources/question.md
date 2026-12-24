# Drill 4: Work with cert-manager's custom resources

**Domain:** Cluster Architecture (CRDs/operators) | **Difficulty:** Medium | **Time:** ~15 min
**Quick Reference:** [cert-manager docs](https://cert-manager.io/docs/) | [kubectl explain / Custom Resources](https://kubernetes.io/docs/concepts/extend-kubernetes/api-extension/custom-resources/) | [kubectl Quick Reference](https://kubernetes.io/docs/reference/kubectl/quick-reference/)
**Playground:** tile "Kubernetes" (single-node from "Kubernetes Playgrounds" also ok), internet required

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (cert-manager running). Start your timer!`

## Task

cert-manager is already installed in the cluster (Namespace
`cert-manager`). The platform team needs an inventory of what it
added to the API, plus a working self-signed certificate:

1. Write the names of ALL CustomResourceDefinitions that belong to
   cert-manager (groups `cert-manager.io` and `acme.cert-manager.io`),
   one per line, into `/opt/course/r4/crds.txt`
2. Using `kubectl api-resources`, write all resources of the API
   group `cert-manager.io` (the command's output) into
   `/opt/course/r4/api-resources.txt`
3. Write the documentation of the field `certificate.spec.subject`
   (full `kubectl explain` output) into
   `/opt/course/r4/subject-doc.txt`
4. Create a ClusterIssuer `selfsigned-issuer` (selfSigned type) and
   in Namespace `project-tls` a Certificate `web-cert`:
   secretName `web-cert-tls`, dnsNames `web.example.local`,
   duration `2160h`, issuerRef pointing at your ClusterIssuer
5. When the Certificate is Ready, use `kubectl get` with
   CUSTOM-COLUMNS to write NAME and SECRET (from .spec.secretName)
   of every Certificate in all namespaces into
   `/opt/course/r4/certs.txt` (header + rows, exactly the
   custom-columns output)

## Acceptance criteria

- [ ] crds.txt lists the cert-manager CRDs
- [ ] api-resources.txt holds the cert-manager.io group listing
- [ ] subject-doc.txt is the explain output for certificate.spec.subject
- [ ] ClusterIssuer and Certificate exist and are Ready; secret web-cert-tls created
- [ ] certs.txt is custom-columns output with NAME and SECRET

## Hints

<details><summary>Hint 1: discovery commands</summary>
`k get crd | grep cert-manager` (both groups match the string),
`k api-resources --api-group=cert-manager.io`,
`k explain certificate.spec.subject`. These work for ANY operator;
cert-manager is just the one the exam likes.
</details>

<details><summary>Hint 2: the resources and the columns</summary>
ClusterIssuer: `spec: {selfSigned: {}}`. Why an EMPTY object: the
Issuer spec is a union, the key you include picks the issuer type
(same idiom as `emptyDir: {}` picking a volume type), and
`k explain clusterissuer.spec.selfSigned` shows every subfield is
optional (no `-required-`), so `{}` is legal. `selfSigned:` with
nothing is YAML null = field NOT set = webhook rejects it.
Certificate needs
secretName, dnsNames, duration and issuerRef {name, kind:
ClusterIssuer}; the cert-manager docs "SelfSigned" page has both
YAMLs. Custom columns:
`k get certificate -A -o custom-columns=NAME:.metadata.name,SECRET:.spec.secretName`.
Readiness: `k -n project-tls get certificate web-cert` shows READY
True once the webhook has signed it.
</details>
