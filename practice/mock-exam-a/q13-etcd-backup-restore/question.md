# Q13: etcd snapshot and restore

**Domain:** Troubleshooting / Cluster Architecture | **Weight:** 8% | **Time:** ~15 min
**Quick Reference:** [Operating etcd clusters for Kubernetes](https://kubernetes.io/docs/tasks/administer-cluster/configure-upgrade-etcd/)

⚠️ Restoring etcd rolls the WHOLE cluster state back. Do this question
LAST in its session, or on a fresh playground.

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

You have been tasked to perform the following etcd operations on the
controlplane node:

1. Run `etcdctl version` and store the full output at
   `/opt/course/13/etcd-version`
2. Create a snapshot of etcd and save it at
   `/opt/course/13/etcd-backup.db`
3. Afterwards, Deployment `backup-target` in Namespace `project-bern`
   gets deleted by accident. Simulate this:
   `kubectl -n project-bern delete deploy backup-target`
4. Restore the cluster from your snapshot so that the Deployment
   exists again. Do NOT simply recreate the Deployment.

## Acceptance criteria

- [ ] `/opt/course/13/etcd-version` holds the etcdctl version output
- [ ] `/opt/course/13/etcd-backup.db` is a valid etcd snapshot
- [ ] Deployment `backup-target` exists again WITH ITS ORIGINAL UID (proof of a real restore)
- [ ] apiserver and etcd healthy afterwards

## Hints

<details><summary>Hint 1: etcdctl needs auth</summary>
etcd runs as a static pod; its manifest
`/etc/kubernetes/manifests/etcd.yaml` lists the cert flags. Snapshot:
`ETCDCTL_API=3 etcdctl snapshot save ... --endpoints=https://127.0.0.1:2379
--cacert=/etc/kubernetes/pki/etcd/ca.crt --cert=/etc/kubernetes/pki/etcd/server.crt
--key=/etc/kubernetes/pki/etcd/server.key` (docs search "etcd backup").
</details>

<details><summary>Hint 2: the restore sequence</summary>
`etcdutl snapshot restore /opt/course/13/etcd-backup.db --data-dir /var/lib/etcd-backup`
(new, non-existing dir), then edit the etcd static pod manifest so
the `etcd-data` hostPath volume points at the new dir. Kubelet
restarts etcd; give the apiserver a minute to reconnect.
`watch crictl ps` to monitor.
</details>
