# Q1: Extract information from a kubeconfig

**Domain:** Cluster Architecture | **Weight:** 4% | **Time:** ~6 min
**Quick Reference:** [Organizing Cluster Access Using kubeconfig Files](https://kubernetes.io/docs/concepts/configuration/organize-cluster-access-kubeconfig/) | [Configure Access to Multiple Clusters](https://kubernetes.io/docs/tasks/access-application-cluster/configure-access-multiple-clusters/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

You are asked to extract the following information from the kubeconfig
file `/opt/course/1/kubeconfig` on the controlplane node. Do NOT change
the kubeconfig file itself.

1. Write all kubeconfig context names into `/opt/course/1/contexts`,
   one per line
2. Write the name of the current context into
   `/opt/course/1/current-context`
3. Write the client-certificate of user `account-0027@internal`
   base64-decoded (plain PEM text) into `/opt/course/1/cert`

## Acceptance criteria

- [ ] `/opt/course/1/contexts` lists exactly the three context names, one per line
- [ ] `/opt/course/1/current-context` contains the current context name
- [ ] `/opt/course/1/cert` contains the decoded PEM certificate of `account-0027@internal`
- [ ] `/opt/course/1/kubeconfig` is unchanged

## Hints

<details><summary>Hint 1: don't read the YAML by eye</summary>
`kubectl config` subcommands accept `--kubeconfig <file>` and have
dedicated views: `get-contexts -o name` and `current-context`.
</details>

<details><summary>Hint 2: the certificate</summary>
`kubectl config view` hides certificate data unless you add `--raw`.
Pull the field with jsonpath and pipe through `base64 -d`:
`k config view --raw -o jsonpath='{.users[?(@.name=="account-0027@internal")].user.client-certificate-data}'`
</details>
