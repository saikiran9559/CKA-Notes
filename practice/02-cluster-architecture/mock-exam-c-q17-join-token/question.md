# Q17: Prepare a join command for a new worker

**Domain:** Cluster Architecture | **Weight:** 4% | **Time:** ~6 min
**Quick Reference:** [kubeadm join](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-join/) | [kubeadm token](https://kubernetes.io/docs/reference/setup-tools/kubeadm/kubeadm-token/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

A new worker node arrives next week. Prepare everything on the
controlplane today:

1. Create a new bootstrap token with a TTL of 2 hours and write the
   COMPLETE join command for it into
   `/opt/course/17/join-command.sh`
2. Independently verify the CA hash: compute the
   discovery-token-ca-cert-hash yourself with openssl from
   `/etc/kubernetes/pki/ca.crt` and write ONLY the hex digest into
   `/opt/course/17/ca-hash.txt`. It must match the hash inside your
   join command.

## Acceptance criteria

- [ ] A non-default token exists in `kubeadm token list` (limited TTL)
- [ ] `join-command.sh` holds a complete `kubeadm join` command with that token
- [ ] `ca-hash.txt` digest equals the real CA public key hash and the one in the join command

## Hints

<details><summary>Hint 1: one command does most of it</summary>
`kubeadm token create --ttl 2h --print-join-command` creates the
token AND prints the full join line including the sha256 hash.
`kubeadm token list` shows it with its TTL.
</details>

<details><summary>Hint 2: the openssl recipe</summary>
Docs page "kubeadm join" carries it verbatim:
`openssl x509 -pubkey -in /etc/kubernetes/pki/ca.crt | openssl rsa
-pubin -outform der 2>/dev/null | openssl dgst -sha256 -hex | sed 's/^.* //'`
That digest (without the sha256: prefix) goes into ca-hash.txt.
</details>
