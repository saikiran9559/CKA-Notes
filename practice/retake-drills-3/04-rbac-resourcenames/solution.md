# Drill 3-4 walkthrough: read ONE secret, not the kingdom

`solution.sh` runs the build end to end; this file explains each
step and WHY every flag and test is shaped the way it is.

## The mental model first

`resourceNames` in an RBAC rule narrows the verbs to specific named
objects. It only works for verbs that TARGET a name at request time:
get, update, patch, delete. It can NOT restrict list, watch, or
create: a list request carries no name, so a rule with resourceNames
simply never matches it. Consequence: granting `list` "for
convenience" next to a resourceNames rule would expose every
secret's existence, which is exactly what least-privilege questions
punish. The flip side confuses people when testing: `can-i get
secrets` (unnamed) asks "for ALL names?" and correctly answers no;
only the NAMED form `secret/report-token` evaluates resourceNames.

## Step 1: create the Role, imperatively

```bash
kubectl create role token-reader -n vault \
  --verb=get --resource=secrets --resource-name=report-token
```

Flag by flag: `--verb=get` only (no list, no watch, per the task);
`--resource=secrets`; `--resource-name=report-token` is the flag
nobody remembers exists, and it writes the `resourceNames` list into
the rule. One command beats hand-writing YAML here.

## Step 2: bind it to the ServiceAccount

```bash
kubectl create rolebinding token-reader-binding -n vault \
  --role=token-reader --serviceaccount=vault:reporter
```

`--serviceaccount` takes `namespace:name` format. The SA `reporter`
already exists (setup created it); the binding is namespaced to
`vault`, matching the Role.

## Step 3: prove the ALLOWED case, named form

```bash
AS="--as=system:serviceaccount:vault:reporter"
kubectl auth can-i get secret/report-token -n vault $AS | tee /root/r3-4-allowed.txt
```

Expected: `yes`. Two details carry the step: the impersonation name
for an SA is always `system:serviceaccount:<ns>:<name>`, and the
NAMED form `secret/report-token` is what makes can-i evaluate
resourceNames at all.

## Step 4: prove the DENIED case

```bash
kubectl auth can-i get secret/db-root-pass -n vault $AS | tee /root/r3-4-denied.txt
```

Expected: `no`. Same verb, same namespace, different name: the
resourceNames boundary holds. This negative proof is half the task;
a Role that says yes to everything would pass step 3 too.

## Step 5: confirm list stays closed

```bash
kubectl auth can-i list secrets -n vault $AS
```

Expected: `no`. If you had granted list, this would say yes and the
reporter could enumerate every secret NAME in vault, defeating the
point. If you test `can-i get secrets` (unnamed) it also says no;
that is CORRECT behavior, not a broken Role: unnamed asks about all
names.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green; both evidence files are in place from steps 3-4.

## What to remember for the exam

- `kubectl create role ... --resource-name=<name>` exists; it is the
  fast path to resourceNames rules.
- resourceNames restricts get/update/patch/delete only; list, watch,
  and create ignore it, so never grant list alongside when the task
  says "this one object only".
- Test with the NAMED form: `can-i get secret/<name>`; the unnamed
  form answers for ALL names and says no even when the Role is
  correct.
- SA impersonation: `--as=system:serviceaccount:<ns>:<name>`.
- Always run the denied case too; the boundary, not the grant, is
  what gets graded.
