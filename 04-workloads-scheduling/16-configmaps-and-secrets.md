# ConfigMaps and Secrets in workloads

When it shows up: "expose key X of ConfigMap Y to the pod as env
var/file", "decode this secret", or a pod stuck in
`CreateContainerConfigError` (a referenced ConfigMap/Secret or key
does not exist). Creation commands live in the cheatsheet; this note
is the CONSUMPTION variants, which is where the time goes.

## The consumption matrix (three shapes x two objects)

One key as one env var:

```yaml
    env:
    - name: <ENV_NAME>
      valueFrom:
        configMapKeyRef:        # or secretKeyRef
          name: <cm-name>
          key: <key>
```

ALL keys as env vars (key names become var names):

```yaml
    envFrom:
    - configMapRef:             # or secretRef
        name: <cm-name>
```

As files in a directory (each key becomes a file named after it,
content = value):

```yaml
    volumeMounts:
    - name: <volume-name>
      mountPath: <path>
  volumes:
  - name: <volume-name>
    configMap:
      name: <cm-name>           # ConfigMap: field is "name"
    # secret:
    #   secretName: <secret-name>   # Secret: field is "secretName"!
```

The volume asymmetry is the trap: `configMap.name` but
`secret.secretName`. Files get mode 0644 by default
(`defaultMode` to change).

## Secrets and base64

`data:` holds base64 values; `kubectl create secret` encodes for you.
Writing YAML by hand, skip base64 entirely with `stringData:` (plain
text, converted on save). Decode in the exam:

```sh
k get secret <secret-name> -o jsonpath='{.data.<key>}' | base64 -d
echo -n '<value>' | base64        # encode (-n matters: no newline)
```

Base64 is encoding, not encryption; anyone who can read the Secret
reads the value.

## Secret types worth recognizing

- `generic`: the default key-value kind
- `docker-registry`: for `imagePullSecrets` (private registry
  questions)
- `tls`: `k create secret tls <secret-name> --cert=<file>
  --key=<file>`; what Ingress TLS questions ask for

## Failure symptom

`CreateContainerConfigError` in kgp = a referenced ConfigMap/Secret
or key is missing (describe names which). Mark a reference
`optional: true` only if the question asks the pod to start anyway.
