# Cluster certificates: where, reading, expiry, renewal

When it shows up: "check when X expires", a component failing with
TLS errors in its logs, the user-CSR flow, or the yearly "cluster
died exactly one year after install" story (that is the cert
expiry anniversary).

## Where they live

| Path | What |
|---|---|
| `/etc/kubernetes/pki/` | apiserver, apiserver-kubelet-client, front-proxy, sa keys, the CA pair |
| `/etc/kubernetes/pki/etcd/` | etcd's own CA, server, peer, healthcheck certs |
| `/var/lib/kubelet/pki/` | the kubelet's serving + client certs (`kubelet-client-current.pem`) |
| inside `/etc/kubernetes/*.conf` | admin/scheduler/controller-manager/kubelet kubeconfigs embed client certs base64 |

## Reading a certificate

```sh
openssl x509 -noout -text -in /etc/kubernetes/pki/apiserver.crt
                                 # everything: Subject, Issuer, Validity, SANs
openssl x509 -noout -dates -in <crt>      # just notBefore/notAfter
openssl x509 -noout -subject -in <crt>    # just CN (user) and O (groups)
openssl req  -noout -subject -in <csr>    # a CSR's claimed identity, BEFORE approving
```

Which question wants which: "is it expired" = -dates; "who does
this cert authenticate" = -subject (CN = username, each O = a
group, system:masters here = RBAC bypass); "does the apiserver
cert cover hostname X" = -text, read the SANs block.

## The whole cluster at once (the time-saver)

```sh
sudo kubeadm certs check-expiration
```

One table: every kubeadm-managed cert, its expiry date, residual
time, and the CA it chains to. On any "find the expiring cert"
task this beats file-by-file openssl. Note what it does NOT list:
the kubelet's own certs (next section) and the CAs' expiries are
shown separately at the bottom (CAs get 10 years, leaf certs 1).

## Renewing

```sh
sudo kubeadm certs renew <name>     # one cert, names from check-expiration
sudo kubeadm certs renew all        # the usual move
```

After renewing, components must RELOAD their certs: restart the
control plane static pods (move the manifests out of
/etc/kubernetes/manifests and back, or restart their containers);
`kubeadm certs renew` prints this reminder itself. If admin.conf
was renewed, refresh your copy: `cp /etc/kubernetes/admin.conf
~/.kube/config`. Upgrades renew everything implicitly, which is
why clusters that upgrade regularly never hit expiry.

Kubelet certs are the exception: they ROTATE AUTOMATICALLY
(rotateCertificates: true in config.yaml), so kubeadm does not
manage them. A broken kubelet cert usually means rotation failed
while the node was off for months; the brute fix is rejoining the
node, the subtle one is deleting
/var/lib/kubelet/pki/kubelet-client-current.pem and restarting the
kubelet with a valid bootstrap token in place.

## Expired-cert failure signatures

- kubectl: `x509: certificate has expired or is not yet valid`
  with a date in the error.
- kubelet journal: the same x509 wording ->
  [06-kubelet.md](06-kubelet.md) crash table.
- apiserver refusing etcd or kubelet connections: its container
  log (via [07-crictl-node-debugging.md](07-crictl-node-debugging.md))
  names which peer cert failed.

Diagnose date problems fast: compare `date` on the node against
the cert's -dates window; VMs with drifted clocks fake "expiry".

## Signing NEW user certs (the other cert task)

The CSR API flow (openssl key+CSR -> CertificateSigningRequest
object with base64 request -> approve -> extract -> RBAC) is its
own topic; the task page "certificate-issue-client-csr" on
kubernetes.io has it copyable end to end. Inspect any CSR's
subject BEFORE approving (command above): what you sign is what
RBAC will trust.
