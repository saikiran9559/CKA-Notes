# Drill 4 walkthrough: cert-manager custom resources

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

An operator like cert-manager extends the API by installing
CustomResourceDefinitions; after that, its kinds behave like built-in
ones. That means your normal toolkit works unchanged: `kubectl get
crd` shows what it added, `kubectl api-resources --api-group=...`
shows names, shortnames and scope, `kubectl explain` reads field docs
straight from the CRD schema, and `kubectl get -o custom-columns`
reports any field you are asked for. The only cert-manager knowledge
this drill needs: ClusterIssuer is cluster-scoped, Certificate is
namespaced, and a selfSigned issuer signs instantly.

## Step 1: inventory the CRDs

```bash
kubectl get crd -o name | grep 'cert-manager.io' | cut -d/ -f2 \
  > /opt/course/r4/crds.txt
cat /opt/course/r4/crds.txt
```

Expected: lines like `certificates.cert-manager.io`,
`challenges.acme.cert-manager.io`. The grep string `cert-manager.io`
matches BOTH groups asked for, and `cut -d/ -f2` strips the
`customresourcedefinition.../` prefix so the file holds bare names,
one per line, as the task demands.

## Step 2: the api-resources listing

```bash
kubectl api-resources --api-group=cert-manager.io \
  > /opt/course/r4/api-resources.txt
cat /opt/course/r4/api-resources.txt
```

Expected: a table with certificaterequests, certificates,
clusterissuers, issuers, their shortnames (cert, ciss, ...) and
NAMESPACED true/false. The `--api-group` filter matters: the grader
rejects a file that still contains core resources like pods.

## Step 3: field docs from the CRD schema

```bash
kubectl explain certificate.spec.subject > /opt/course/r4/subject-doc.txt
head -5 /opt/course/r4/subject-doc.txt
```

Expected: the explain output describing X509 subject fields
(organizations, countries, ...). The CRD carries an OpenAPI schema,
so `explain` is your offline documentation for ANY operator.

## Step 4: create the ClusterIssuer and Certificate

```bash
kubectl apply -f - <<'EOF'
apiVersion: cert-manager.io/v1
kind: ClusterIssuer
metadata:
  name: selfsigned-issuer
spec:
  selfSigned: {}
---
apiVersion: cert-manager.io/v1
kind: Certificate
metadata:
  name: web-cert
  namespace: project-tls
spec:
  secretName: web-cert-tls
  duration: 2160h
  dnsNames:
  - web.example.local
  issuerRef:
    name: selfsigned-issuer
    kind: ClusterIssuer
EOF
```

Every field is dictated by the task: names, namespace, secretName,
dnsName, duration `2160h`, issuerRef pointing at the ClusterIssuer
(kind matters: without `kind: ClusterIssuer` it would look for a
namespaced Issuer). `selfSigned: {}` must be an EMPTY OBJECT: the
key you include picks the issuer type, and `selfSigned:` with
nothing after it is YAML null, which the webhook rejects as "field
not set". The ClusterIssuer gets no namespace: it is cluster-scoped
(step 2's listing told you so).

## Step 5: wait for Ready

```bash
kubectl -n project-tls wait --for=condition=Ready certificate/web-cert --timeout=120s
kubectl -n project-tls get certificate,secret
```

Expected: the wait returns within seconds (selfSigned signs
instantly), READY shows True, and a Secret `web-cert-tls` of type
`kubernetes.io/tls` exists. Only now does the step 6 report make
sense.

## Step 6: the custom-columns report

```bash
kubectl get certificate -A \
  -o custom-columns=NAME:.metadata.name,SECRET:.spec.secretName \
  > /opt/course/r4/certs.txt
cat /opt/course/r4/certs.txt
```

Expected:

```
NAME       SECRET
web-cert   web-cert-tls
```

Custom columns take `HEADER:.json.path` pairs; `-A` covers all
namespaces. The grader wants exactly this output, header plus rows.

## Step 7: prove it

```bash
bash lab.sh verify
```

All checks green, including Certificate Ready and the tls Secret.

## What to remember for the exam

- The operator-inventory toolkit is generic: `get crd | grep`,
  `api-resources --api-group=`, `explain kind.spec...`,
  `get -o custom-columns=`. Works for any CRD-based task.
- A union-type spec field selecting a variant must be an empty
  OBJECT (`selfSigned: {}`), never a bare key, same idiom as
  `emptyDir: {}`.
- ClusterIssuer is cluster-scoped (no namespace), Certificate is
  namespaced; `api-resources` tells you the scope when unsure.
- `issuerRef.kind: ClusterIssuer` is required when referencing a
  ClusterIssuer; the default kind is Issuer.
- Redirect command output to the asked file EXACTLY as produced;
  graders compare against the real command's output.
