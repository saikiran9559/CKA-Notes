# Q2 walkthrough: onboard a user with a client certificate

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

Kubernetes has no User objects. A "user" is whatever CN a client
certificate carries, signed by the cluster CA. The pipeline is
always the same: an existing key + CSR file becomes a
CertificateSigningRequest API object (request = the CSR base64'd on
one line, signer `kubernetes.io/kube-apiserver-client`, usages
`client auth`), an admin approves it, the signed cert appears in
`.status.certificate`, and RBAC then binds the USER name (the CN) to
permissions. The kubeconfig just packages cluster + cert + key into
a context. Nothing works until the approve step: a Pending CSR has
an empty `.status.certificate` forever.

## Step 1: create the CSR object

```bash
REQ=$(base64 < /opt/course/2/jane.csr | tr -d '\n')

kubectl apply -f - <<EOF
apiVersion: certificates.k8s.io/v1
kind: CertificateSigningRequest
metadata:
  name: jane
spec:
  request: ${REQ}
  signerName: kubernetes.io/kube-apiserver-client
  expirationSeconds: 86400
  usages:
  - client auth
EOF
```

Each dictated field: `request` must be the CSR file base64'd with
newlines stripped (`tr -d '\n'`), or the API rejects it.
`signerName: kubernetes.io/kube-apiserver-client` picks the built-in
signer for API client auth; `usages` must be exactly `client auth`
for this signer. `expirationSeconds: 86400` is the asked-for 24h.
`kubectl get csr jane` now shows CONDITION Pending.

## Step 2: approve and extract the certificate

```bash
kubectl certificate approve jane
kubectl get csr jane     # Approved,Issued
kubectl get csr jane -o jsonpath='{.status.certificate}' | base64 -d > /opt/course/2/jane.crt
openssl x509 -noout -subject -in /opt/course/2/jane.crt
```

Expected: `subject=CN = jane`. Approval triggers the controller to
sign; the cert lands base64-encoded in `.status.certificate` a
moment later (solution.sh polls briefly). If the field is empty, you
skipped the approve, the number one trap on this task.

## Step 3: RBAC for the USER jane

```bash
kubectl -n project-jupiter create role jane-access \
  --verb=get --verb=list --verb=watch \
  --resource=pods --resource=deployments \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl -n project-jupiter create rolebinding jane-access \
  --role=jane-access --user=jane \
  --dry-run=client -o yaml | kubectl apply -f -
```

The binding subject is `--user=jane`, matching the certificate CN,
not a ServiceAccount. Verbs are only get/list/watch, so jane can
read but not delete, exactly what the grader checks.

## Step 4: build the kubeconfig

```bash
KC=/opt/course/2/jane.kubeconfig
SERVER=$(kubectl config view -o jsonpath='{.clusters[0].cluster.server}')
kubectl config view --raw -o jsonpath='{.clusters[0].cluster.certificate-authority-data}' \
  | base64 -d > /tmp/q2-ca.crt

kubectl config --kubeconfig="$KC" set-cluster kubernetes \
  --server="$SERVER" --certificate-authority=/tmp/q2-ca.crt --embed-certs=true
kubectl config --kubeconfig="$KC" set-credentials jane \
  --client-certificate=/opt/course/2/jane.crt \
  --client-key=/opt/course/2/jane.key --embed-certs=true
kubectl config --kubeconfig="$KC" set-context jane@cluster \
  --cluster=kubernetes --user=jane
kubectl config --kubeconfig="$KC" use-context jane@cluster
```

The server URL and CA come from the admin config (steal, do not
retype). `--embed-certs=true` inlines the files as base64 data so
the kubeconfig is self-contained, which the task demands. The
context name must be exactly `jane@cluster`, and `use-context` sets
it as current so the file works without `--context`.

## Step 5: prove it

```bash
kubectl --kubeconfig /opt/course/2/jane.kubeconfig get pods -n project-jupiter
kubectl --kubeconfig /opt/course/2/jane.kubeconfig delete pod -n project-jupiter --all   # Forbidden
bash lab.sh verify
```

The get succeeds, the delete is Forbidden: authentication (cert) and
authorization (Role) both verified in one go.

## What to remember for the exam

- CSR flow: base64 one-liner -> CSR object -> approve -> extract
  `.status.certificate` -> base64 -d. No approve, no certificate.
- For API client auth the signer is
  `kubernetes.io/kube-apiserver-client` and usages exactly
  `["client auth"]`; other combos get denied or never signed.
- Certificate users are bound with subject kind User (`--user=`),
  and the name must equal the cert CN.
- Kubeconfigs are built fastest with
  `kubectl config --kubeconfig=<file> set-cluster / set-credentials /
  set-context / use-context`, with `--embed-certs=true` when the
  file must be portable.
- Take the API server URL and CA from the existing admin kubeconfig
  instead of typing them.
