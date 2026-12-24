# Q11: Secrets three ways: decode, mount, inject

**Domain:** Workloads & Scheduling | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Secrets](https://kubernetes.io/docs/concepts/configuration/secret/) | [Distribute Credentials Securely Using Secrets](https://kubernetes.io/docs/tasks/inject-data-application/distribute-credentials-secure/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Work with Secrets in Namespace `project-secure`:

1. The existing Secret `db-creds` holds a `password` key. Decode
   it and write the plain value into `/opt/course/11/password.txt`
2. Create a new Secret `api-key` with the literal
   `key=K8S-D-11-KEY`
3. Create Pod `vault-client` (image `busybox:1.36`, command
   `sleep 1d`) which:
   - mounts `db-creds` READ-ONLY at `/etc/creds`
   - exposes the api-key value as env var `API_KEY`
     (via secretKeyRef)
4. Prove both paths inside the Pod:
   `cat /etc/creds/password` and `echo $API_KEY`

## Acceptance criteria

- [ ] `password.txt` holds the decoded value
- [ ] Secret `api-key` exists with the dictated literal
- [ ] Pod mounts db-creds read-only AND injects API_KEY via secretKeyRef
- [ ] Both values readable inside the running Pod

## Hints

<details><summary>Hint 1: decoding</summary>
`k -n project-secure get secret db-creds -o jsonpath='{.data.password}' | base64 -d`
(data is ALWAYS base64 in the API; stringData only exists at write
time).
</details>

<details><summary>Hint 2: the two consumption blocks</summary>
Volume: `volumes: [{name: creds, secret: {secretName: db-creds}}]`
plus a volumeMount with `readOnly: true`. Env:
`env: [{name: API_KEY, valueFrom: {secretKeyRef: {name: api-key, key: key}}}]`.
Docs search "secret" -> "Distribute Credentials Securely".
</details>
