# Reaching a Service by name

- Same namespace: just the name
  `http://<svc-name>`
- Other namespace: append the namespace
  `http://<svc-name>.<namespace>`
- Full form (always works):
  `http://<svc-name>.<namespace>.svc.cluster.local`

CoreDNS resolves all three; the short forms work because the pod's
`/etc/resolv.conf` search list appends `<own-namespace>.svc.cluster.local`
and `svc.cluster.local`. Pods (unlike Services) get
`<hyphenated-pod-ip>.<namespace>.pod.cluster.local`.
