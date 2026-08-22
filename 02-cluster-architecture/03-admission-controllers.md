# Admission controllers

When it shows up: "enable/disable admission plugin X on the
apiserver", "why did this object get modified/rejected after authz
passed", or explaining why every pod magically has a ServiceAccount.
New in the 2025 course material.

## Where they sit

Every API request passes three gates, in order:

1. Authentication (who are you)
2. Authorization (may you do this verb on this resource)
3. Admission controllers (is the OBJECT acceptable; may change it)

Only then is the object written to etcd. RBAC cannot inspect object
contents; admission controllers can, that is their reason to exist.

## Mutating vs validating

- Mutating controllers CHANGE the request object (run FIRST), e.g.
  DefaultStorageClass adds a storageClassName to PVCs that have none;
  the ServiceAccount controller injects the default SA into pods.
- Validating controllers ACCEPT or REJECT (run after mutation), e.g.
  NamespaceLifecycle rejects objects aimed at a nonexistent or
  terminating namespace.

Order matters and is fixed: mutate first, then validate, so
validators see the final object. The webhook variants
(MutatingAdmissionWebhook / ValidatingAdmissionWebhook) call OUT to
services you deploy, which is how tools like Kyverno and cert-manager
hook in; for CKA know they exist and where they sit.

## Enabling and disabling (the hands-on task)

Apiserver flags, edited in the static pod manifest
`/etc/kubernetes/manifests/kube-apiserver.yaml`:

```yaml
    - --enable-admission-plugins=NodeRestriction,<plugin-name>
    - --disable-admission-plugins=<plugin-name>
```

Save the file; the kubelet restarts the apiserver itself. Several
plugins are compiled in and enabled by default (NamespaceLifecycle,
ServiceAccount, DefaultStorageClass, NodeRestriction among them);
list the current default set from the binary:

```sh
kubectl exec -n kube-system kube-apiserver-<node-name> -- \
  kube-apiserver -h | grep enable-admission-plugins
ps aux | grep kube-apiserver | grep admission   # what is set right now
```

## The edit is a live wire

While the apiserver restarts, kubectl is DEAD for ~10-20 seconds;
that is normal, wait. If it never returns, you typoed the manifest:
diagnose from the node with `crictl ps -a` and
`crictl logs <container-id>` (kubectl cannot help while the apiserver
is down; see
[../01-troubleshooting/01-component-locations.md](../01-troubleshooting/01-component-locations.md)).
A misspelled plugin name in the flag prevents the apiserver from
starting at all.
