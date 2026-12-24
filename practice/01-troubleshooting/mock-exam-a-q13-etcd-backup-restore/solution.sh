#!/usr/bin/env bash
# Q13 solution.
# Exam path:
#   cat /etc/kubernetes/manifests/etcd.yaml   # read the cert flags +
#                                             # current --data-dir
#   docs search "etcd backup" has the exact snapshot command.
# Restore mechanics (single controlplane, static-pod etcd):
#   - etcdUTL restores the snapshot into a NEW directory
#   - pointing the etcd-data hostPath at that dir and letting kubelet
#     restart the static pod is the docs-faithful move
#   - the apiserver will crashloop for ~1 min while etcd flips; that
#     is expected, watch crictl ps until both run again
set -euo pipefail

ETCD_CERTS="--cacert=/etc/kubernetes/pki/etcd/ca.crt \
  --cert=/etc/kubernetes/pki/etcd/server.crt \
  --key=/etc/kubernetes/pki/etcd/server.key"

# 1. version
etcdctl version > /opt/course/13/etcd-version
cat /opt/course/13/etcd-version

# 2. snapshot (needs auth against https://127.0.0.1:2379)
ETCDCTL_API=3 etcdctl snapshot save /opt/course/13/etcd-backup.db \
  --endpoints=https://127.0.0.1:2379 $ETCD_CERTS

# 3. the "accident"
kubectl -n project-bern delete deploy backup-target

# 4. restore into a NEW data dir
RESTORE_DIR=/var/lib/etcd-backup
rm -rf $RESTORE_DIR
if command -v etcdutl >/dev/null 2>&1; then
  etcdutl snapshot restore /opt/course/13/etcd-backup.db --data-dir $RESTORE_DIR
else
  ETCDCTL_API=3 etcdctl snapshot restore /opt/course/13/etcd-backup.db --data-dir $RESTORE_DIR
fi

# point the etcd static pod at the restored dir. Only the hostPath
# volume needs the change: --data-dir stays /var/lib/etcd INSIDE the
# container, the hostPath decides what backs it.
sed -i "s|path: /var/lib/etcd$|path: ${RESTORE_DIR}|" /etc/kubernetes/manifests/etcd.yaml

echo "waiting for etcd + apiserver to come back (can take ~90s)..."
sleep 10
for i in $(seq 1 45); do
  kubectl get deploy backup-target -n project-bern >/dev/null 2>&1 && break
  sleep 4
done

kubectl get deploy -n project-bern
echo "done; run: bash lab.sh verify"
