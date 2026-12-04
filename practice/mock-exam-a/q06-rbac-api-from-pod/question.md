# Q6: RBAC for a ServiceAccount, then query the API from inside a Pod

**Domain:** Cluster Architecture | **Weight:** 7% | **Time:** ~12 min
**Quick Reference:** [Using RBAC Authorization](https://kubernetes.io/docs/reference/access-authn-authz/rbac/) | [Accessing the API from a Pod](https://kubernetes.io/docs/tasks/run-application/access-api-from-pod/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Do the following in Namespace `project-swan`:

1. Create a ServiceAccount `secret-reader`
2. Create a Role and a RoleBinding, both named `secret-reader` as
   well. They should allow the ServiceAccount ONLY to get and list
   Secrets in that Namespace, nothing more.
3. Create a Pod named `api-contact` of image `nginx:1-alpine` which
   uses that ServiceAccount
4. Exec into the Pod and use `curl` to manually query all Secrets
   from the Kubernetes API. Write the API response (JSON) into
   `/opt/course/6/result.json` on the controlplane node.

## Acceptance criteria

- [ ] SA, Role, RoleBinding `secret-reader` exist and are wired together
- [ ] Role allows get+list on secrets only (no other resources, no other verbs)
- [ ] Pod `api-contact` runs with serviceAccountName secret-reader
- [ ] `/opt/course/6/result.json` contains a SecretList API response

## Hints

<details><summary>Hint 1: fast RBAC creation</summary>
`k -n project-swan create role secret-reader --verb=get --verb=list --resource=secrets`
and `k -n project-swan create rolebinding secret-reader --role=secret-reader --serviceaccount=project-swan:secret-reader`.
Test with `k auth can-i list secrets -n project-swan --as=system:serviceaccount:project-swan:secret-reader`.
</details>

<details><summary>Hint 2: the curl from inside</summary>
Inside the Pod the token is at
`/var/run/secrets/kubernetes.io/serviceaccount/token` and the API is
reachable at `https://kubernetes.default.svc.cluster.local`. Docs search
"access api from pod". Use
`curl -s -k https://kubernetes.default/api/v1/namespaces/project-swan/secrets -H "Authorization: Bearer $TOKEN"`
(or --cacert the CA file instead of -k), then redirect the exec
output into the file on the controlplane.
</details>
