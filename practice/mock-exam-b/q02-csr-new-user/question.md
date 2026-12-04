# Q2: Onboard a new user with a client certificate (CSR flow)

**Domain:** Cluster Architecture | **Weight:** 7% | **Time:** ~14 min
**Quick Reference:** [Issue a Certificate for a Kubernetes API Client Using a CSR](https://kubernetes.io/docs/tasks/tls/certificate-issue-client-csr/) | [Certificate Signing Requests](https://kubernetes.io/docs/reference/access-authn-authz/certificate-signing-requests/) | [Using RBAC Authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Developer `jane` needs cluster access through a client certificate.
Her private key and CSR file already exist at `/opt/course/2/jane.key`
and `/opt/course/2/jane.csr` (CN=jane).

1. Create a CertificateSigningRequest object named `jane` for that
   CSR, usable for API client authentication (correct signerName and
   usages), with an expirationSeconds of 86400
2. Approve it and export the issued certificate to
   `/opt/course/2/jane.crt`
3. In Namespace `project-jupiter` allow jane to get, list and watch
   Pods and Deployments (Role and RoleBinding both named
   `jane-access`, binding the USER jane)
4. Build a kubeconfig at `/opt/course/2/jane.kubeconfig` with
   context `jane@cluster` (embedded certs) so that
   `kubectl --kubeconfig /opt/course/2/jane.kubeconfig get pods -n project-jupiter`
   works

## Acceptance criteria

- [ ] CSR `jane`: signer kubernetes.io/kube-apiserver-client, usage client auth, Approved+Issued
- [ ] `/opt/course/2/jane.crt` is the issued cert with CN=jane
- [ ] Role/RoleBinding `jane-access` bind User jane to get/list/watch pods+deployments only
- [ ] The kubeconfig works: jane can list pods in project-jupiter but cannot delete them

## Hints

<details><summary>Hint 1: the CSR object</summary>
Docs search "certificate signing request" -> "Issue a Certificate
for a Kubernetes API Client Using A CertificateSigningRequest" has
the full YAML. `spec.request` is the CSR file base64'd on ONE line:
`cat jane.csr | base64 | tr -d "\n"`. signerName must be
`kubernetes.io/kube-apiserver-client`, usages `["client auth"]`.
</details>

<details><summary>Hint 2: after approval</summary>
`kubectl certificate approve jane`, then the cert appears in
`.status.certificate` (base64): extract with jsonpath and `base64 -d`.
Kubeconfig: `kubectl config --kubeconfig=<file> set-cluster/set-credentials
--embed-certs=true --client-certificate=... --client-key=.../set-context/use-context`.
Steal the cluster server+CA from `/etc/kubernetes/admin.conf`.
</details>
