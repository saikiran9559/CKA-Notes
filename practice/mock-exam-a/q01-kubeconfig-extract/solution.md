# Q01 walkthrough: extract information from a kubeconfig

`solution.sh` runs the fix end to end; this file explains each step
and WHY the next command follows from the previous one's output.

## The mental model first

A kubeconfig is just YAML, but you should never parse it by eye when
`kubectl config` can do it for you. Every `kubectl config` subcommand
accepts `--kubeconfig <file>`, so you can query ANY kubeconfig without
touching your own `~/.kube/config` or the file itself. Three views
cover this whole task: `get-contexts -o name` for the context list,
`current-context` for the active one, and `view --raw` with jsonpath
for credentials. The one real trap: `config view` REDACTS certificate
data unless you add `--raw`.

## Step 1: look at what you are working with

```bash
kubectl --kubeconfig /opt/course/1/kubeconfig config get-contexts
```

Expected: a table of three contexts with a `*` marking the current
one. This confirms the file parses and shows the names you are about
to extract. The task wants names only, one per line, so the table
format is not the final answer.

## Step 2: write the context names

```bash
KC=/opt/course/1/kubeconfig
kubectl --kubeconfig $KC config get-contexts -o name > /opt/course/1/contexts
```

Expected: nothing on screen, three bare names in the file. The
`-o name` flag strips the table down to exactly the format the grader
wants, no awk needed.

## Step 3: write the current context

```bash
kubectl --kubeconfig $KC config current-context > /opt/course/1/current-context
```

Expected: the file holds one line, the context that had the `*` in
step 1. `current-context` prints the raw name with no decoration, so
redirecting it is already the answer.

## Step 4: extract and decode the client certificate

```bash
kubectl --kubeconfig $KC config view --raw \
  -o jsonpath='{.users[?(@.name=="account-0027@internal")].user.client-certificate-data}' \
  | base64 -d > /opt/course/1/cert
```

Two things matter here:

1. `--raw`: without it the output shows `DATA+OMITTED` instead of the
   base64 string, and you would decode nothing.
2. The jsonpath filter `?(@.name=="account-0027@internal")` selects
   the one user entry by name, so the command keeps working even if
   the users appear in a different order.

`client-certificate-data` is base64-encoded PEM, so piping through
`base64 -d` restores the plain text the task asks for.

## Step 5: sanity-check the outputs

```bash
cat /opt/course/1/contexts /opt/course/1/current-context
head -2 /opt/course/1/cert
```

Expected: three context names, then the current one, then the cert
file starting with `-----BEGIN CERTIFICATE-----`. If the cert file
starts with garbage, you forgot `--raw` or decoded twice.

## Step 6: prove it

```bash
bash lab.sh verify
```

All checks green, including the one that confirms the kubeconfig file
itself is unchanged: every command above only READ it.

## What to remember for the exam

- `kubectl config <subcommand> --kubeconfig <file>` works on any
  kubeconfig; never open the YAML and copy strings by hand.
- `config view` hides credentials; `--raw` is mandatory when you need
  `client-certificate-data` or `client-key-data`.
- Certificate data in kubeconfigs is base64-encoded PEM; `| base64 -d`
  is the last mile.
- `get-contexts -o name` and `current-context` output exactly the
  bare-name format graders ask for; redirect them straight to a file.
- Read-only tasks still fail if you accidentally run `config use-context`
  or similar against the target file; stick to view commands.
