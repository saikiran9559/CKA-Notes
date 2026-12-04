# Service types and the three ports

When it shows up: "expose the deployment on node port 30080", a
connectivity task where traffic dies at the Service, or simply
reading a Service manifest under time pressure. The three port fields
are the trap; ingress-era daily work rarely touches them.

## The three ports (memorize the directions)

```yaml
spec:
  ports:
  - port: 80          # the Service's own port (on its ClusterIP)
    targetPort: 8080  # the container's port; DEFAULT = same as port
    nodePort: 30080   # NodePort type only; DEFAULT = auto from 30000-32767
```

Read it as a path: client -> `nodePort` (on every node's IP) ->
`port` (on the ClusterIP) -> `targetPort` (in the pod).

## Types (default: ClusterIP)

| Type | Reach | Note |
|---|---|---|
| ClusterIP | inside the cluster only | the default when `type` is omitted |
| NodePort | every node's IP at the nodePort | still has a ClusterIP too |
| LoadBalancer | cloud LB in front | on clusters without a cloud, stays `<pending>` forever, that is expected, not broken |
| ExternalName | none; returns a DNS CNAME | no selector, no endpoints |

## The NodePort exam twist

`k expose` has NO flag to set a specific nodePort. When the question
dictates one:

```sh
k expose deploy <deploy-name> --name=<svc-name> --port=<svc-port> \
  --target-port=<container-port> --type=NodePort $do > svc.yaml
# then add "nodePort: <n>" under the ports entry in vim, apply
```

(`k create service nodeport` does take `--node-port`, but it guesses
the selector as `app: <svc-name>` instead of copying the workload's
labels, the silent-no-endpoints trap; prefer expose + edit.)

## Proving a Service in iptables (killer.sh p2 style)

kube-proxy turns every Service into iptables rules on EVERY node.
Some tasks ask to confirm this and save the proof:

```sh
# run on each node (ssh in), one output file per the task's path
iptables-save | grep p2-service > /course/p2/iptables.txt
```

Grep for the Service NAME, not the IP; the rules carry the
`<namespace>/<svc-name>` string in their comments. If the task wants
all nodes in one file, append with `>>` for the second and later
nodes instead of `>`.

## When traffic dies at the Service

`k describe svc <svc-name>`: `Endpoints: <none>` means selector
mismatch (see the golden rule in
[../04-workloads-scheduling/01-labels-and-selectors.md](../04-workloads-scheduling/01-labels-and-selectors.md));
endpoints present but no reply usually means wrong `targetPort`.
DNS names for reaching it: [01-service-dns.md](01-service-dns.md).
