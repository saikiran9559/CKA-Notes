# Navigating the official docs during the exam

The exam is open book, but only barely: knowing WHERE things are in
the docs is worth as many points as knowing Kubernetes.

## What is allowed

Inside the PSI remote desktop you get one extra browser tab, limited
to these sites (per the Linux Foundation allowed-resources policy):

- https://kubernetes.io/docs
- https://kubernetes.io/blog
- https://helm.sh/docs
- https://gateway-api.sigs.k8s.io

The search box on kubernetes.io/docs is allowed, but never click a
result that leaves those domains; external pages (Stack Overflow,
GitHub, Google) are a violation. Kustomize's own docs site is NOT on
the list, so kustomize syntax must be memorized.

You cannot bring bookmarks: the exam browser is a fresh Firefox inside
a remote Ubuntu desktop. Practice landing on pages via the docs search
box, not via a bookmark bar or Google.

## Fastest routes to the money pages

Each exam question links the relevant doc page directly; try that link
first before searching. When searching, short exact terms work best:

| Need | Search term | Page (under kubernetes.io) |
|---|---|---|
| kubectl syntax dump | "quick reference" | /docs/reference/kubectl/quick-reference/ |
| etcd backup/restore | "operating etcd" | /docs/tasks/administer-cluster/configure-upgrade-etcd/ |
| cluster upgrade | "upgrade kubeadm" | /docs/tasks/administer-cluster/kubeadm/kubeadm-upgrade/ |
| PV/PVC YAML | "persistent volumes" | /docs/concepts/storage/persistent-volumes/ |
| network policy YAML | "network policies" | /docs/concepts/services-networking/network-policies/ |
| RBAC examples | "rbac" | /docs/reference/access-authn-authz/rbac/ |
| ConfigMap in pod | "configure pod configmap" | /docs/tasks/configure-pod-container/configure-pod-configmap/ |
| DaemonSet/probes/etc | resource name | Concepts page; Ctrl+F for "kind:" to jump to YAML |

Watch out: page titles and URL slugs differ. The etcd page is titled
"Operating etcd clusters for Kubernetes" but lives at
configure-upgrade-etcd; search by title words, verify by content.

Habits that save minutes:

- Copy YAML from the docs with the code block copy button, never
  retype it. Then edit names/images to match the question.
- Ctrl+F inside a page for "kind:" or a field name; docs pages are
  long and scrolling wastes time. Example: on the etcd page, Ctrl+F
  "snapshot save" jumps straight to the backup command and
  "snapshot restore" to the restore command.
- Prefer the Tasks section over Concepts when you need a procedure
  (upgrade, etcd, DNS debugging); Tasks pages are command sequences.

## Docs without the browser

Often faster than the docs tab:

```sh
kubectl explain pod.spec.containers.livenessProbe   # field docs
kubectl explain deploy.spec --recursive | less       # full tree
kubectl create <resource> --help                     # imperative flags with examples
kubectl api-resources                                # names, shortnames, api groups
```

`kubectl explain` answers most "what is this field called" questions
without leaving the terminal, and it is always version-correct.
