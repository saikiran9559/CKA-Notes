# Q14 walkthrough: read and renew cluster certificates

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A kubeadm cluster keeps its PKI as plain files under
`/etc/kubernetes/pki/`; the apiserver's SERVER certificate is
`apiserver.crt`. Two tools read the same truth: `openssl x509`
inspects the file directly, and `kubeadm certs check-expiration`
prints a nicer table built from those same files. Knowing both
matters because in a broken-apiserver scenario only openssl still
works; kubeadm's table is the convenience, the file is the source.
Renewal is also per-certificate: `kubeadm certs renew apiserver`
touches exactly this one, not the whole bundle.

## Step 1: read the expiry straight from the file with openssl

```bash
openssl x509 -noout -enddate -in /etc/kubernetes/pki/apiserver.crt
```

Expected:

```
notAfter=Dec 24 10:00:00 2027 GMT
```

`-noout -enddate` prints only the line you need instead of the full
`-text` dump. The task wants the DATE (the value after `notAfter=`)
written to a file, so strip the prefix next.

## Step 2: write the notAfter value to the answer file

```bash
openssl x509 -noout -enddate -in /etc/kubernetes/pki/apiserver.crt \
  | cut -d= -f2 > /opt/course/14/expiration
cat /opt/course/14/expiration
```

Expected: just the date, e.g. `Dec 24 10:00:00 2027 GMT`.
`cut -d= -f2` splits on `=` and keeps the right-hand side. Always
`cat` the answer file afterwards; a silent redirect to a wrong path
scores zero and you would never notice.

## Step 3: cross-check with kubeadm

```bash
kubeadm certs check-expiration | grep -w apiserver
```

Expected: the `apiserver` row, whose EXPIRES column shows the same
date as step 1. The grep uses `-w` so `apiserver` does not also
match `apiserver-etcd-client` and `apiserver-kubelet-client`. Same
date from both tools confirms you read the right file; if they ever
disagreed, you grabbed the wrong .crt.

## Step 4: write the renewal command to the script file

```bash
echo 'kubeadm certs renew apiserver' > /opt/course/14/kubeadm-renew-certs.sh
```

The task asks for the command that renews EXACTLY the apiserver
certificate, so the sub-target is `apiserver`, not `all`. If you
forget the sub-target names, `kubeadm certs renew --help` lists
them. Do not run the renewal; the question only wants the command
stored in the file.

## Step 5: prove it

```bash
cat /opt/course/14/expiration
cat /opt/course/14/kubeadm-renew-certs.sh
bash lab.sh verify
```

The verifier re-reads `apiserver.crt` itself, normalizes both dates
to timestamps, and compares; it also greps the script for
`kubeadm certs renew apiserver`. Both checks green means done.

## What to remember for the exam

- kubeadm PKI lives in `/etc/kubernetes/pki/`; the apiserver server
  cert is `apiserver.crt`. Client certs have longer names, do not
  confuse them.
- `openssl x509 -noout -enddate -in <crt>` is the fastest expiry
  read and the only method that works when the apiserver is down.
- `kubeadm certs check-expiration` for the overview,
  `kubeadm certs renew <target>` for a single cert, `renew all` for
  everything; `--help` lists the targets if you blank.
- When a task says "write X into a file", echo or redirect, then
  `cat` the file to confirm content and path before moving on.
