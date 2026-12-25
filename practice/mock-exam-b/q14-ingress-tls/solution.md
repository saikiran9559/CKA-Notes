# Q14 walkthrough: Ingress with TLS

`solution.sh` runs the fix end to end; this file explains each step
and WHY each piece looks the way it does.

## The mental model first

TLS on an Ingress is two objects wired together. First, a Secret of
TYPE `kubernetes.io/tls`, which the API only accepts with the keys
`tls.crt` and `tls.key`; `kubectl create secret tls` produces exactly
that shape from a cert/key file pair. Second, the Ingress carries a
`spec.tls` LIST where each entry names the hosts it covers and the
`secretName` holding their certificate. The controller matches the
incoming SNI hostname against `tls.hosts`; if the host in your rule
is not also listed under tls, the controller serves its default
self-signed cert instead. No controller is installed here, so the
grading is purely on the spec being right.

## Step 1: create the TLS Secret from the provided files

```bash
kubectl -n project-venus create secret tls shop-tls \
  --cert=/opt/course/14/shop.crt --key=/opt/course/14/shop.key
```

Expected: `secret/shop-tls created`.

Why this exact command: `create secret tls` sets the secret type to
`kubernetes.io/tls` and stores the files under `tls.crt`/`tls.key`.
The classic wrong answer is `create secret generic` with the same
two files; the bytes are identical but the TYPE is `Opaque`, and the
check (and real controllers) reject it. With the secret in place,
the Ingress can reference it by name.

## Step 2: create the Ingress with the tls block

```bash
kubectl apply -f - <<'EOF'
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: shop
  namespace: project-venus
spec:
  ingressClassName: nginx
  tls:
  - hosts:
    - shop.venus.example.com
    secretName: shop-tls
  rules:
  - host: shop.venus.example.com
    http:
      paths:
      - path: /
        pathType: Prefix
        backend:
          service:
            name: shop
            port:
              number: 80
EOF
```

Expected: `ingress.networking.k8s.io/shop created`.

Each dictated field, and why it is there:

- `ingressClassName: nginx`: the task dictates the class; without
  it no controller would ever claim this Ingress.
- `tls` is a LIST of objects: `hosts` (another list) plus
  `secretName`. The host under tls MUST be the SAME string as the
  host in the rule, `shop.venus.example.com`; a mismatch means the
  controller cannot pair the cert with the rule and falls back to
  its default certificate.
- `secretName: shop-tls` points at the Secret from step 1, in the
  same namespace; Ingress cannot reference secrets across
  namespaces.
- The rule routes host `shop.venus.example.com`, path `/` with
  `pathType: Prefix`, to Service `shop` port 80. Note the backend
  port nesting in networking.k8s.io/v1: `service.port.number`, not
  the old `servicePort`.

If you prefer imperative, the equivalent one-liner exists:
`kubectl -n project-venus create ingress shop --class=nginx
--rule="shop.venus.example.com/*=shop:80,tls=shop-tls"`.

## Step 3: eyeball both objects

```bash
kubectl -n project-venus get ingress,secret
```

Expected: Ingress `shop` with HOSTS `shop.venus.example.com` and
PORTS `80, 443` (the 443 appears because a tls block exists), and
Secret `shop-tls` of TYPE `kubernetes.io/tls` with DATA `2`. If the
PORTS column shows only 80, your tls block did not parse; if the
secret TYPE says Opaque, you created a generic secret.

## Step 4: prove it

```bash
bash lab.sh verify
```

All checks green: secret type and content match the provided
cert/key pair, and the Ingress carries the tls block plus the
correct rule.

## What to remember for the exam

- `kubectl create secret tls <name> --cert=... --key=...` is the
  only shape that yields type kubernetes.io/tls; generic secrets
  with the same files fail TLS checks.
- `spec.tls` is a list; each entry needs `hosts` AND `secretName`,
  and the tls host must repeat the rule host exactly.
- In networking.k8s.io/v1 the backend is
  `service: {name, port: {number}}`; muscle memory from v1beta1
  (`serviceName`/`servicePort`) will not validate.
- No controller installed means no ADDRESS on the Ingress and no
  curl test; grading on spec only is common in labs, so get the
  YAML right rather than hunting for a missing endpoint.
- Fastest path to correct YAML: search the docs for "ingress tls"
  and adapt the example, or use
  `kubectl create ingress --rule="host/*=svc:port,tls=secret"`.
