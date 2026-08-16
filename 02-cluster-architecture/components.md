# Control plane components, in one line each

Short memory hooks first; detail only where the exam needs it. For
where each component runs and where its config lives, see
[component-locations.md](../01-troubleshooting/component-locations.md).

| Component | Remember it as | What it does |
|---|---|---|
| kube-apiserver | the front door | Only entry point; everything (kubectl, kubelet, controllers) talks to the cluster through it |
| etcd | the memory | Key-value store holding all cluster state; lose it, lose the cluster (hence backups) |
| kube-scheduler | the matchmaker | Picks WHICH node a new pod should run on; does not run anything itself |
| kube-controller-manager | the thermostat | Control loops that push actual state toward desired state (node, replication, endpoints controllers and more) |
| kubelet | the node foreman | One per node; registers the node, starts pods the apiserver assigns, reports status back |
| kube-proxy | the traffic cop | One per node; turns Service IPs into real pod IPs (iptables/ipvs rules) |
| container runtime | the engine | Actually runs the containers (containerd via CRI); kubelet gives it orders |
| CoreDNS | the phone book | Resolves service and pod names inside the cluster |

Flow worth replaying in your head, `kubectl create deploy` end to end:

1. kubectl sends the request to the **apiserver** (front door)
2. apiserver validates it and writes it to **etcd** (memory)
3. **controller-manager** (thermostat) sees a Deployment without pods
   and creates them via the apiserver
4. **scheduler** (matchmaker) assigns each pending pod a node
5. the **kubelet** (foreman) on that node sees its assignment and
   tells the **container runtime** (engine) to start the containers
6. **kube-proxy** (traffic cop) wires up Service routing to the new
   pods, **CoreDNS** (phone book) makes the Service name resolvable

Every step goes THROUGH the apiserver; components never talk to etcd
or each other directly. That is why a dead apiserver freezes the whole
cluster (kubectl included) while existing pods keep running: kubelet
and the runtime already have their orders.
