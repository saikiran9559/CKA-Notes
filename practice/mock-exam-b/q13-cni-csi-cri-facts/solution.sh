#!/usr/bin/env bash
# Q13 solution.
# The three extension interfaces and where each one shows itself:
#   CNI - config dir /etc/cni/net.d/ (file name reveals the plugin),
#         agent DaemonSet in kube-system
#   CRI - kubelet's containerRuntimeEndpoint
#         (/var/lib/kubelet/config.yaml) and the node's
#         containerRuntimeVersion in nodeInfo; crictl speaks it
#   CSI - CSIDriver API objects (k get csidrivers), CSINode per node
set -euo pipefail

CONF_FILE="/etc/cni/net.d/$(ls /etc/cni/net.d/ | head -1)"
case "$CONF_FILE" in
  *cilium*) CNI=cilium ;;
  *calico*) CNI=calico ;;
  *flannel*) CNI=flannel ;;
  *weave*) CNI=weave ;;
  *) CNI=$(basename "$CONF_FILE") ;;
esac

SOCK=$(grep containerRuntimeEndpoint /var/lib/kubelet/config.yaml | awk '{print $2}' | tr -d '"')
CRIV=$(kubectl get node controlplane -o jsonpath='{.status.nodeInfo.containerRuntimeVersion}')
CSIN=$(kubectl get csidrivers --no-headers 2>/dev/null | wc -l | tr -d ' ')

cat > /opt/course/13/extensions.txt <<EOF
cni-plugin: ${CNI}
cni-config: ${CONF_FILE}
cri-socket: ${SOCK}
cri-version: ${CRIV}
csi-drivers: ${CSIN}
EOF

cat /opt/course/13/extensions.txt
echo "done; run: bash lab.sh verify"
