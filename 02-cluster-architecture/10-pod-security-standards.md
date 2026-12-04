# Pod Security Standards: namespace labels that gate pods

When it shows up: "ensure namespace X only runs restricted pods",
a pod that a Deployment silently fails to create, or kubectl
suddenly printing Warning: would violate PodSecurity. Docs: search
"pod security standards" (the profiles) and "pod security
admission" (the labels); both pages are allowed and copyable.

## The pieces

- **Pod Security STANDARDS** = three PROFILES (what a pod may do).
- **Pod Security ADMISSION** = the built-in admission controller
  (PodSecurity, on by default) that applies a profile to a
  NAMESPACE via labels. No objects to create; labels are the API.

## The three profiles

| Profile | Meaning |
|---|---|
| privileged | no restrictions; for system/infra namespaces |
| baseline | blocks known escalations: privileged containers, hostNetwork/hostPID/hostPath, added capabilities beyond default... |
| restricted | hardened: everything baseline plus runAsNonRoot, drop ALL capabilities, seccompProfile RuntimeDefault, no privilege escalation |

What `restricted` forces INTO your pod spec (the part to recognize
and write):

```yaml
    securityContext:                  # container-level
      allowPrivilegeEscalation: false
      runAsNonRoot: true
      capabilities:
        drop: ["ALL"]
      seccompProfile:
        type: RuntimeDefault
```

## The namespace labels (the whole mechanism)

```
pod-security.kubernetes.io/<MODE>=<PROFILE>
pod-security.kubernetes.io/<MODE>-version=v1.34   # optional pin, default latest
```

Three MODES, independent and combinable:

| Mode | On violation |
|---|---|
| enforce | pod REJECTED at admission |
| warn | pod allowed; kubectl shows a Warning to the user |
| audit | pod allowed; the event in the AUDIT LOG gets a violation annotation ([09-audit-policy.md](09-audit-policy.md) is where those lines land) |

```sh
k label ns payments pod-security.kubernetes.io/enforce=restricted
k label ns payments pod-security.kubernetes.io/enforce-version=v1.34
# the migration-safe combo: enforce the floor, observe the target
k label ns payments \
  pod-security.kubernetes.io/enforce=baseline \
  pod-security.kubernetes.io/warn=restricted \
  pod-security.kubernetes.io/audit=restricted
```

Labels are plain labels: `k get ns payments --show-labels` to read,
`--overwrite` to change, `k label ns payments pod-security.kubernetes.io/warn-`
(trailing minus) to remove.

## THE trap: enforce rejects PODS, not workloads

`k create deploy` into an enforced namespace SUCCEEDS; the
Deployment and ReplicaSet exist, but the RS's pod creations bounce
off admission, silently from the deployment's point of view:
0/3 ready, no pods, nothing obviously wrong.

Where the evidence hides:

```sh
k describe rs <rs-name> -n payments     # Events: FailedCreate ...
                                        # "violates PodSecurity restricted:v1.34:
                                        #  allowPrivilegeEscalation != false, ..."
k get events -n payments | grep -i forbidden
```

The violation message LISTS every missing field; fixing the pod
template to match the securityContext block above is the fix. A
"deployment stuck at 0 ready with no pods" symptom should trigger
this check right after the quota check.

## Dry-running a profile against existing pods

```sh
k label --dry-run=server --overwrite ns payments \
  pod-security.kubernetes.io/enforce=restricted
# prints a Warning PER EXISTING POD that would violate: a free
# pre-flight before enforcing on a brownfield namespace
```

Existing running pods are never evicted by adding labels; modes
act at admission time (enforce gates new/updated pods only).

## Memory hook

Three profiles (privileged < baseline < restricted), three modes
(enforce rejects, warn talks, audit writes to the audit log), all
as namespace labels `pod-security.kubernetes.io/<mode>=<profile>`.
The exam trap is the silent Deployment: the rejection lives in the
ReplicaSet's events.
