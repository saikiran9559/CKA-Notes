# Drill 1: Install the Kubernetes packages from .deb files and configure the CRI

**Domain:** Cluster Architecture, Installation & Configuration | **Difficulty:** Hard | **Time:** ~20 min
**Quick Reference:** [Installing kubeadm](https://kubernetes.io/docs/setup/production-environment/tools/kubeadm/install-kubeadm/) | [Container Runtimes](https://kubernetes.io/docs/setup/production-environment/container-runtimes/)
**Playground:** KillerCoda "Ubuntu" (plain VM, NO Kubernetes preinstalled)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready (bare machine confirmed). Start your timer!`

## Task

This bare Ubuntu machine will become a Kubernetes controlplane
tomorrow. Prepare EVERYTHING below today; nothing may rely on a
cluster existing yet.

1. Kernel prerequisites, persistent across reboots:
   - modules `overlay` and `br_netfilter` loaded now AND listed in
     `/etc/modules-load.d/k8s.conf`
   - sysctls applied now AND persisted in `/etc/sysctl.d/k8s.conf`:
     `net.bridge.bridge-nf-call-iptables=1`,
     `net.bridge.bridge-nf-call-ip6tables=1`,
     `net.ipv4.ip_forward=1`
2. Container runtime (the CRI):
   - install `containerd` from the distro packages
   - write the FULL default config to `/etc/containerd/config.toml`
     (`containerd config default`), then enable the systemd cgroup
     driver (`SystemdCgroup = true` in the runc options)
   - restart containerd and enable it on boot
3. Point crictl at the runtime: `/etc/crictl.yaml` with
   `runtime-endpoint: unix:///run/containerd/containerd.sock`;
   `crictl info` must work
4. Kubernetes packages, latest stable minor, FROM .DEB FILES:
   - find the latest stable version: `curl -Ls https://dl.k8s.io/release/stable.txt`
   - add the matching pkgs.k8s.io apt repository (keyring + sources
     file) for that minor
   - DOWNLOAD the `.deb` files for `kubeadm`, `kubelet`, `kubectl`
     (plus their `kubernetes-cni` and `cri-tools` dependencies) into
     `/opt/course/r1/debs/` using `apt-get download`
   - install them FROM THOSE FILES with `dpkg -i` (fix any missing
     deps with `apt-get install -f -y`), then `apt-mark hold` all
     three
   - enable the kubelet service (it will crash-loop until
     `kubeadm init` runs; that is expected and fine)

## Acceptance criteria

- [ ] Modules loaded + persisted; all three sysctls active + persisted
- [ ] containerd active+enabled with SystemdCgroup = true in the full default config
- [ ] `crictl info` exits 0 via the configured endpoint
- [ ] kubeadm/kubelet/kubectl installed at the latest stable minor, all three held
- [ ] The `.deb` files are present in /opt/course/r1/debs/
- [ ] kubelet enabled (NOT necessarily running)

## Hints

<details><summary>Hint 1: the docs carry every command</summary>
"Installing kubeadm" has the modules/sysctl block and the pkgs.k8s.io
repo setup verbatim (keyring to /etc/apt/keyrings/, sources line with
signed-by). "Container Runtimes" has the containerd config default +
SystemdCgroup edit. Copy, paste, adjust the minor version in the two
repo lines.
</details>

<details><summary>Hint 2: the .deb twist</summary>
`apt-get download kubeadm kubelet kubectl kubernetes-cni cri-tools`
drops the files into the CURRENT directory (cd into the target dir
first). `dpkg -i *.deb` may complain about ordering; running it once,
then `apt-get install -f -y`, settles everything. `apt-mark hold
kubeadm kubelet kubectl` prevents surprise upgrades, exactly like
before a cluster upgrade.
</details>

<details><summary>Hint 3: why SystemdCgroup matters</summary>
kubeadm clusters run the kubelet with the systemd cgroup driver;
containerd defaults to cgroupfs in its generated config. Mismatched
drivers = pods randomly failing after init. This single line is the
most-forgotten step of the whole bootstrap.
</details>
