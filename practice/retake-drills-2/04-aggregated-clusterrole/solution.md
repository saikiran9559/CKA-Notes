# Drill 2-4 walkthrough: a ClusterRole that assembles itself

`solution.sh` runs the build end to end; this file explains each
object and WHY every dictated field is there.

## The mental model first

An aggregated ClusterRole is a LABEL QUERY over other ClusterRoles.
The parent declares the query in `aggregationRule`; a control-plane
controller keeps `parent.rules` equal to the union of every matching
role's rules, continuously. Three consequences:

1. Whatever you write into the parent's `rules` is overwritten; it
   is display-only output, never input.
2. Granting MORE later means creating another labeled role; the
   parent and the binding never change. That is the whole point of
   the pattern, and why the task says "no edits to the parent".
3. The built-ins work the same way: `view`, `edit`, `admin` are
   aggregated parents too, which is why adding a labeled role can
   extend them.

## Step 1: create the two building-block roles

```bash
kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitor-core
  labels:
    rbac.example.com/aggregate-to-monitor: "true"
rules:
- apiGroups: [""]
  resources: ["pods", "services"]
  verbs: ["get", "list"]
---
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitor-nodes
  labels:
    rbac.example.com/aggregate-to-monitor: "true"
rules:
- apiGroups: [""]
  resources: ["nodes"]
  verbs: ["get", "list"]
EOF
```

The label is the only thing that makes them "members"; pods,
services, and nodes are all in the core API group, hence
`apiGroups: [""]`. Verbs are exactly `get, list`: no `watch`, no
`delete`, because the verifier checks the negative too.

## Step 2: create the aggregated parent

```bash
kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRole
metadata:
  name: monitor-all
aggregationRule:
  clusterRoleSelectors:
  - matchLabels:
      rbac.example.com/aggregate-to-monitor: "true"
rules: []        # placeholder; the controller overwrites this
EOF
```

`clusterRoleSelectors` is a LIST of selectors; one matchLabels entry
matching our label is enough. `rules: []` is honest: writing rules
here would be pointless because the controller replaces them.

## Step 3: watch the controller fill in the rules

```bash
kubectl get clusterrole monitor-all -o yaml | sed -n '/^rules:/,$p'
```

Expected within a second or two: the union of both child roles
(pods, services, nodes with get/list) sitting under `rules`, written
by the controller, not by you. If `rules` stays empty, the label on
the children does not match the selector; compare them character by
character.

## Step 4: bind the parent to the group

```bash
kubectl apply -f - <<'EOF'
apiVersion: rbac.authorization.k8s.io/v1
kind: ClusterRoleBinding
metadata:
  name: monitor-all-binding
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: monitor-all
subjects:
- apiGroup: rbac.authorization.k8s.io
  kind: Group
  name: monitoring
EOF
```

Only the PARENT is bound. The children never get bindings; their
rules flow into the parent, which is what makes future extensions
binding-free. Groups (unlike ServiceAccounts) take
`apiGroup: rbac.authorization.k8s.io` in subjects.

## Step 5: prove it with impersonation

```bash
kubectl auth can-i list nodes --as=jane --as-group=monitoring | tee /root/r2-4-cani.txt
kubectl auth can-i delete pods -A --as=jane --as-group=monitoring
```

Expected: `yes` then `no`. `--as-group` never travels alone; a group
does not authenticate by itself, so a user (`--as=jane`, any name)
must carry it. The `yes` goes to `/root/r2-4-cani.txt` as evidence;
the `no` is the least-privilege proof.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green.

## What to remember for the exam

- `aggregationRule.clusterRoleSelectors[].matchLabels` on the parent;
  matching roles' rules are UNIONed in by a controller; anything you
  wrote in the parent's `rules` is overwritten.
- Extend permissions later by creating another labeled ClusterRole;
  never edit the parent or the binding.
- `--as-group` requires `--as` beside it; test the negative case
  (`can-i delete pods` must say no) as well as the positive.
- Bind the parent only; children carry rules plus the label, nothing
  else.
- Built-in `view`/`edit`/`admin` are aggregated the same way; the
  label pattern `*-to-<parent>` is a convention worth copying.
