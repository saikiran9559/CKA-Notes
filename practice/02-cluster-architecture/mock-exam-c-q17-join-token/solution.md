# Q17 walkthrough: prepare a join command for a new worker

`solution.sh` runs the fix end to end; this file explains each step
and WHY the join command has two independent halves of trust.

## The mental model first

`kubeadm join` carries mutual authentication in one line:

1. The bootstrap TOKEN lets the NEW NODE authenticate itself to the
   cluster (the apiserver accepts it for the initial TLS bootstrap).
2. The `--discovery-token-ca-cert-hash sha256:<digest>` lets the new
   node verify it is talking to the RIGHT cluster: it pins the
   cluster CA's public key, so a man-in-the-middle with a different
   CA is rejected.

Tokens are short-lived by design (default 24h; this task dictates
2h), so for a node arriving "next week" you would normally mint the
token on join day; here the point is knowing the commands. The task
also makes you recompute the CA hash with openssl, independently of
kubeadm, and match the two: identical digests prove the printed join
command is genuine.

## Step 1: create the token and print the full join command

```bash
kubeadm token create --ttl 2h --print-join-command \
  > /opt/course/17/join-command.sh
cat /opt/course/17/join-command.sh
```

Expected, one line:

```
kubeadm join <apiserver-ip>:6443 --token abcdef.0123456789abcdef \
  --discovery-token-ca-cert-hash sha256:<64-hex-digest>
```

One command does everything: creates a fresh token with the dictated
2h TTL AND prints the complete join line including endpoint, token,
and CA hash. Redirecting straight into
`/opt/course/17/join-command.sh` satisfies the "complete join
command in a file" requirement; never hand-assemble the line when
`--print-join-command` exists.

## Step 2: confirm the token and its TTL

```bash
kubeadm token list
```

Expected: the new token listed with a TTL close to 2h (shown as
remaining time) and the usages/description kubeadm set for bootstrap
tokens. This is the graded "non-default token with limited TTL".
Bootstrap tokens are actually Secrets in kube-system; `kubeadm token`
is just the friendly interface to them.

## Step 3: recompute the CA hash with openssl

```bash
openssl x509 -pubkey -in /etc/kubernetes/pki/ca.crt \
  | openssl rsa -pubin -outform der 2>/dev/null \
  | openssl dgst -sha256 -hex | sed 's/^.* //' \
  > /opt/course/17/ca-hash.txt
cat /opt/course/17/ca-hash.txt
```

Expected: a single 64-character hex digest. The pipeline, verbatim
from the kubeadm join docs, does: extract the PUBLIC KEY from the CA
certificate -> convert it to DER encoding -> sha256 it -> strip
openssl's `(stdin)= ` prefix with sed so ONLY the digest lands in the
file. Note it hashes the CA's public key, not the whole certificate;
hashing ca.crt directly gives a different, wrong digest.

## Step 4: match the two digests

```bash
cat /opt/course/17/ca-hash.txt
grep -o 'sha256:[a-f0-9]*' /opt/course/17/join-command.sh
```

Expected: the digest in ca-hash.txt equals the hex after `sha256:`
in the join command. That equality is the whole security story: an
admin can hand the join command to someone racking the new node, and
anyone can re-derive the hash from the CA to confirm nothing was
tampered with. The verifier checks exactly this match.

## Step 5: prove it

```bash
bash lab.sh verify
```

All checks green: limited-TTL token exists, join-command.sh holds a
complete kubeadm join with that token, ca-hash.txt equals the real
CA public key hash and the one in the command.

## What to remember for the exam

- `kubeadm token create --print-join-command` is the one-liner for
  "add a worker"; add `--ttl` when a lifetime is dictated.
- The join line authenticates both ways: token = node proves itself
  to the cluster, ca-cert-hash = node verifies the cluster.
- The openssl hash recipe lives on the "kubeadm join" docs page;
  it hashes the CA PUBLIC KEY in DER form, and the sed strips the
  prefix so only the digest remains.
- `kubeadm token list` shows existing tokens and TTLs; tokens are
  Secrets in kube-system under the hood.
- Expired token on join day? Just `kubeadm token create` again; the
  CA hash never changes unless the CA does.
