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

## Debugging-tool caveat: busybox nslookup lies about short names

busybox's nslookup does NOT walk the resolv.conf search list: it
queries the literal name only, so `nslookup db` and even
`nslookup kubernetes.default` return NXDOMAIN from a busybox pod on
a perfectly healthy cluster. Apps are unaffected (the libc resolver
does use the search list); only the debugging TOOL is lying.

Rules that follow:

- When testing DNS from busybox, always query the FULL name:
  `nslookup db.prod.svc.cluster.local`.
- Short-name NXDOMAIN from busybox proves NOTHING; before declaring
  DNS broken, retry with the FQDN.
- For real DNS debugging use the image the k8s docs recommend:
  `registry.k8s.io/e2e-test-images/jessie-dnsutils:1.3` (its
  nslookup and dig honor search domains and ndots).
