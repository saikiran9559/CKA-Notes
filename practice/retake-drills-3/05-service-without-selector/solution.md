# Drill 3-5 walkthrough: a Service with no selector

`solution.sh` runs the build end to end; this file explains each
object and WHY every dictated field is there.

## The mental model first

A Service is ONLY a stable name plus a virtual IP. WHO stands behind
it normally comes from the selector: the endpoint controller watches
matching pods and writes EndpointSlices. Drop the selector and that
controller does NOTHING; no slices appear, and you own the backend
list yourself by creating an EndpointSlice whose
`kubernetes.io/service-name` label points at the Service. kube-proxy
treats hand-made slices exactly like generated ones, with one catch:
endpoints without `conditions.ready: true` are skipped. This is the
docs' recipe for pointing a cluster-internal name at a backend the
selector cannot reach (another team's namespace, an external
database) when ExternalName/CNAMEs are banned.

## Step 1: get the backend's IP

```bash
PG_IP=$(kubectl get pod pg -n legacy -o jsonpath='{.status.podIP}')
echo "legacy pod IP: $PG_IP"
```

Expected: an IP like `192.168.x.x`. The slice will carry this
literal IP; nothing else links shop's Service to legacy's pod.

## Step 2: create the Service WITHOUT a selector

```bash
kubectl apply -f - <<EOF
apiVersion: v1
kind: Service
metadata:
  name: db
  namespace: shop
spec:                      # no selector on purpose
  ports:
  - port: 80
    targetPort: 80
EOF
```

Type defaults to ClusterIP, which the task wants. The MISSING
selector is the load-bearing part: with one, the endpoint controller
would manage the slices and fight your hand-made one. The DNS name
`db.shop.svc.cluster.local` now exists but routes nowhere yet.

## Step 3: create the EndpointSlice that backs it

```bash
kubectl apply -f - <<EOF
apiVersion: discovery.k8s.io/v1
kind: EndpointSlice
metadata:
  name: db-1
  namespace: shop
  labels:
    kubernetes.io/service-name: db     # the ONLY link to the Service
addressType: IPv4
ports:
- name: ""
  protocol: TCP
  port: 80
endpoints:
- addresses:
  - "${PG_IP}"
  conditions:
    ready: true                        # kube-proxy skips non-ready
EOF
```

Field by field:
- the slice lives in `shop`, the SERVICE's namespace, even though
  the IP belongs to a pod in `legacy`; slices always sit next to
  their Service.
- `kubernetes.io/service-name: db` is the entire binding; name
  `db-1` is just convention. Forget the label and nothing happens,
  silently.
- `addressType: IPv4` and a `ports` entry mirroring the Service port.
- `conditions.ready: true`: without it the endpoint exists but
  kube-proxy will not send traffic; the symptom is a timeout with
  everything "looking right".

## Step 4: check the wiring before curling

```bash
kubectl get endpointslices -n shop
```

Expected: `db-1   IPv4   <PG_IP>:80`. If the ENDPOINTS column is
empty or the slice is missing, fix the label or the slice before
touching the client; testing through DNS now just adds variables.

## Step 5: prove it end to end

```bash
kubectl exec -n shop tester -- wget -qO- -T 3 http://db.shop.svc.cluster.local | head -2
```

Expected: the database pod's page (nginx HTML in this lab). DNS
resolved the Service, the VIP forwarded to the hand-fed IP across
the namespace boundary. Nothing in `legacy` was moved, labeled, or
fronted.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green.

## What to remember for the exam

- No selector = no controller-managed endpoints; YOU create the
  EndpointSlice, in the Service's namespace, labeled
  `kubernetes.io/service-name: <svc>`.
- That label is the only Service-slice link; a missing label fails
  silently. `kubectl get endpointslices -n <ns>` is the wiring check.
- `conditions.ready: true` per endpoint, or kube-proxy ignores it;
  "everything looks right but times out" usually means ready is
  missing.
- This pattern beats ExternalName when CNAMEs are banned, and it is
  the standard answer for "cluster name -> IP outside selector
  reach".
- The docs page "Services without selectors" contains the exact YAML
  to copy during the exam.
