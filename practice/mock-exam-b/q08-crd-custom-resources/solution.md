# Q8 walkthrough: CRDs and custom resources

`solution.sh` runs the task end to end; this file explains each step
and WHY the order of operations matters.

## The mental model first

A CustomResourceDefinition teaches the API server a NEW type; a
custom resource is then ordinary YAML against that type, applied and
listed like any Pod or Deployment. Because the CRD carries an
openAPIV3Schema, `kubectl explain` works on the new kind the moment
the CRD reaches the Established condition. The discovery tour worth
memorizing for any unknown API: `k get crd | grep <group>` to find
the definitions, `k api-resources | grep -i <kind>` for shortnames
and scope, `k explain <plural>.spec` for the field documentation.
Everything in this task is that tour plus one apply.

## Step 1: install the CRD and wait for Established

```bash
kubectl apply -f /opt/course/8/crd.yaml
kubectl wait --for=condition=Established crd/backups.ops.rebels.org --timeout=60s
```

Expected: `customresourcedefinition.apiextensions.k8s.io/backups.ops.rebels.org created`
then `... condition met`. The wait is not decoration: right after
apply there is a short window where the API has the CRD object but
has not served the new endpoint yet; an immediate `explain` or
create can race ahead and fail. Established means the type is live.

## Step 2: write the explain output for the spec

```bash
kubectl explain backups.spec > /opt/course/8/spec-fields.txt
cat /opt/course/8/spec-fields.txt
```

Expected: the documentation block for `backups.spec`, listing fields
like `target` and `schedule` with their types. Two things to note:
explain takes the PLURAL resource name (`backups`), and the output
is exactly what you need for the next step, because it tells you
which spec fields the instance must carry.

## Step 3: create the custom resource

```bash
kubectl apply -f - <<'EOF'
apiVersion: ops.rebels.org/v1
kind: Backup
metadata:
  name: nightly-db
  namespace: project-saturn
spec:
  target: postgres
  schedule: "0 2 * * *"
EOF
```

Field by field:

- `apiVersion` is `<group>/<version>` from the CRD:
  `ops.rebels.org/v1`.
- `kind: Backup` is the CRD's kind, capitalized as defined.
- The dictated values go under spec exactly as the explain output
  describes them; the cron string is QUOTED because `0 2 * * *`
  would otherwise be mangled by YAML.
- Namespace `project-saturn` works because the CRD is
  namespace-scoped (visible in `k api-resources`).

## Step 4: list the group's CRDs into the file

```bash
kubectl get crd -o name | grep 'ops.rebels.org' | cut -d/ -f2 > /opt/course/8/crds.txt
cat /opt/course/8/crds.txt
```

Expected: `backups.ops.rebels.org` (one name per line; the grep
catches every CRD of the group if there are more). `-o name` prints
`customresourcedefinition.../backups.ops.rebels.org`, so `cut -d/ -f2`
strips the type prefix, leaving the bare names the task asks for.

## Step 5: sanity-check the instance

```bash
kubectl -n project-saturn get backups
```

Expected: `nightly-db` listed. The new type behaves like any builtin:
get, describe, delete, even `-o yaml` all work, which is the whole
point of CRDs.

## Step 6: run the grader

```bash
bash lab.sh verify
```

Expected: all green: CRD Established, spec-fields.txt holds the
explain output, Backup `nightly-db` carries target postgres and the
0 2 * * * schedule, crds.txt lists the group's CRDs.

## What to remember for the exam

- CRD installed is not CRD usable; wait for
  `--for=condition=Established` before explain/create, or a fast
  script loses the race.
- `kubectl explain <plural>.spec` documents any CRD that ships an
  openAPIV3Schema; it is the fastest way to learn an unknown API on
  the exam, no docs tab needed.
- A custom resource is plain YAML: apiVersion `<group>/<version>`,
  the CRD's kind, then spec fields from explain.
- Quote cron strings in YAML; unquoted `* * *` is an alias/parse
  hazard.
- `kubectl get crd -o name | grep <group> | cut -d/ -f2` turns the
  typed names into the bare list "one per line" tasks want.
