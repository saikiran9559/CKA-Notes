# Control plane components, in one line each

Kubernetes is Greek for helmsman, and the whole system maps neatly
onto a harbor: worker nodes are cargo ships carrying containers, the
control plane is the port that runs the fleet. Memory hooks first;
detail only where the exam needs it. For where each component runs
and where its config lives, see
[01-component-locations.md](../01-troubleshooting/01-component-locations.md).

| Component | Remember it as | What it does |
|---|---|---|
| kube-apiserver | the harbor control tower | Only entry point; ships, cranes, and offices all talk to the port through it |
| etcd | the harbor logbook | Records which container sits on which ship (all cluster state); lose the logbook, lose the harbor (hence backups) |
| kube-scheduler | the crane dispatcher | Picks WHICH ship (node) a new container (pod) goes on, by capacity and constraints; loads nothing itself |
| kube-controller-manager | the harbor offices | The ship office watches ship health (node controller), the cargo office keeps container counts right (replication controller): loops pushing actual toward desired |
| kubelet | the ship's captain | One per ship; registers the ship with the port, executes loading orders from the tower, reports status back |
| kube-proxy | the ship-to-ship radio | One per ship; routes traffic so a Service address reaches the right containers on any ship (iptables/ipvs rules) |
| container runtime | the deck crew | Actually loads and runs the containers (containerd via CRI); the captain gives the orders |
| CoreDNS | the ship registry | Look up a Service or pod by name instead of remembering berth numbers (IPs) |

Flow worth replaying in your head, `kubectl create deploy` end to end:

1. the request docks at the **control tower** (apiserver)
2. the tower validates it and enters it in the **logbook** (etcd)
3. the **cargo office** (controller-manager) notices ordered
   containers are not loaded anywhere and requests them via the tower
4. the **crane dispatcher** (scheduler) picks a ship (node) with room
   for each pending container (pod)
5. that ship's **captain** (kubelet) sees the order and has the
   **deck crew** (container runtime) load and start the containers
6. the **radio** (kube-proxy) wires up Service routing to the new
   containers, and the **registry** (CoreDNS) makes the name findable

Every step goes THROUGH the control tower; captains and offices never
write the logbook or talk to each other directly. That is why a dead
apiserver freezes the whole harbor (kubectl included) while loaded
ships keep sailing: the captains and deck crews already have their
orders.
