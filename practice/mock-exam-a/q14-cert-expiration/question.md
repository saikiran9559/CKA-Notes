# Q14: How long are the cluster certificates valid?

**Domain:** Cluster Architecture | **Weight:** 4% | **Time:** ~6 min
**Quick Reference:** [Certificate Management with kubeadm](https://kubernetes.io/docs/tasks/administer-cluster/kubeadm/kubeadm-certs/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Perform some tasks on cluster certificates on the controlplane node:

1. Check how long the kube-apiserver SERVER certificate is valid
   using openssl. Write the expiration date (the `notAfter` value)
   into `/opt/course/14/expiration`.
2. Run the kubeadm command that lists all certificate expiration
   dates and confirm both methods show the same date for the
   apiserver certificate.
3. Write the kubeadm command that would renew the kube-apiserver
   certificate into `/opt/course/14/kubeadm-renew-certs.sh`.

## Acceptance criteria

- [ ] `/opt/course/14/expiration` contains the exact notAfter date of apiserver.crt
- [ ] `/opt/course/14/kubeadm-renew-certs.sh` contains the renew command for the apiserver cert

## Hints

<details><summary>Hint 1: which file is the server cert?</summary>
kubeadm clusters keep PKI in `/etc/kubernetes/pki/`; the apiserver
server certificate is `apiserver.crt`. Read it with
`openssl x509 -noout -enddate -in ...` (or `-text` and look for
Validity / Not After).
</details>

<details><summary>Hint 2: the kubeadm side</summary>
`kubeadm certs check-expiration` lists all of them;
`kubeadm certs renew apiserver` renews exactly this one
(`kubeadm certs renew --help` shows the sub-targets).
</details>
