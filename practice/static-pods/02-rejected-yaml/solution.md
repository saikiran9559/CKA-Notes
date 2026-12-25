# Scenario 02 walkthrough: manifest in the right place, pod still missing

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

When a static pod manifest is in the CORRECT directory but no pod
appears, the kubelet read the file and REJECTED it, usually a YAML
or type error. The rejection is invisible in kubectl because the
mirror pod is only created after a successful parse; the error
exists in exactly one place, the kubelet's journal. The second tool
this scenario drills: `kubectl apply --dry-run=server` abuses the
apiserver as a YAML validator, and its error messages name the
exact bad field and expected type far more clearly than the
journal. Fix the file in place, and the kubelet picks it up.

## Step 1: confirm the symptom precisely

```bash
kubectl get po
ls /etc/kubernetes/manifests/
```

Expected: no `cache-static` pod, not even Pending, yet
`cache-static.yaml` IS in the manifests directory. Location is
ruled out, so unlike scenario 01 the kubelet definitely SAW this
file. A seen-but-absent manifest means a rejection, and rejections
get logged.

## Step 2: read the kubelet's journal

```bash
journalctl -u kubelet --no-pager | grep -i cache
```

Expected (wording varies by version):

```
could not process manifest ... cannot unmarshal string into ... ContainerPort
```

The kubelet names the file and hints at the field: something in
the ports section is a string where an integer belongs. The journal
is noisy, so sharpen the diagnosis with a cleaner validator.

## Step 3: let the apiserver name the exact field

```bash
kubectl apply --dry-run=server -f /etc/kubernetes/manifests/cache-static.yaml
```

Expected:

```
spec.containers[0].ports[0].containerPort: invalid type
```

Root cause found: the manifest has `containerPort: "6379"`. The
quotes make 6379 a STRING, and containerPort is typed as an
integer. YAML happily stores either; the type check only happens
at decode time, which is why a single pair of quotes can kill an
entire pod.

## Step 4: fix the manifest in place

```bash
sudo sed -i 's/containerPort: "6379"/containerPort: 6379/' /etc/kubernetes/manifests/cache-static.yaml
```

Only the quotes go; image `redis:7.2-alpine` and port 6379 stay
exactly as the task dictates. Editing in place (sed or vi) keeps
the file at the required path, which the acceptance criteria check.

## Step 5: validate, then let the kubelet pick it up

```bash
kubectl apply --dry-run=server -f /etc/kubernetes/manifests/cache-static.yaml
sleep 8
kubectl get po "cache-static-$(hostname)"
```

Expected: the dry-run now prints `pod/cache-static created
(server dry run)`, proving the YAML decodes cleanly; when dry-run
passes, the kubelet will accept it too. A few seconds later the
mirror pod shows `1/1 Running`. No restart of the kubelet is
needed; it rescans the directory and retries changed files on its
own.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green: pod Running, manifest still at its original
path, image and containerPort as dictated.

## What to remember for the exam

- File in staticPodPath but no pod = the kubelet REJECTED it; the
  error lives only in `journalctl -u kubelet`, never in kubectl.
- `kubectl apply --dry-run=server -f <file>` is the fastest YAML
  validator on the exam: it names the exact field and expected
  type, and changes nothing.
- Quoted numbers are the classic poison: `containerPort: "6379"`
  is a string, ports and replica counts must be bare integers.
- Fix static pods by editing THE FILE; the kubelet re-reads it
  within seconds, no restarts.
- Contrast with scenario 01: silent journal = wrong directory,
  noisy journal = bad manifest. The journal decides which problem
  you have.
