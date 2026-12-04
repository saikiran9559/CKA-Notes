# Q10: The ConfigMap that cannot be edited

**Domain:** Workloads & Scheduling | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [ConfigMaps](https://kubernetes.io/docs/concepts/configuration/configmap/) | [Configure a Pod to Use a ConfigMap](https://kubernetes.io/docs/tasks/configure-pod-container/configure-pod-configmap/)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

The Deployment `web` in Namespace `project-config` reads its
environment from ConfigMap `app-config` via envFrom. The value of
`DB_HOST` is wrong: it must be `db.prod.internal` instead of
`db.staging.internal`. Your colleague tried `kubectl edit` and got
rejected.

1. Find out why the ConfigMap cannot be changed
2. Create a NEW ConfigMap `app-config-v2` with the corrected
   `DB_HOST` and the unchanged `APP_MODE` key, ALSO immutable
3. Switch the Deployment to it and roll out
4. Delete the old ConfigMap `app-config`
5. Confirm `DB_HOST` inside a running Pod is `db.prod.internal`

## Acceptance criteria

- [ ] `app-config-v2` immutable, DB_HOST=db.prod.internal, APP_MODE kept
- [ ] Deployment envFrom references app-config-v2
- [ ] Old `app-config` deleted
- [ ] Live Pod env shows the new DB_HOST

## Hints

<details><summary>Hint 1: the rejection</summary>
`k -n project-config get cm app-config -o yaml` shows
`immutable: true`. Immutable ConfigMaps/Secrets cannot be updated,
only deleted and recreated; the kubelet also stops watching them
(that is their performance benefit). The safe production pattern is
versioned names: app-config-v2.
</details>

<details><summary>Hint 2: env is snapshot at container start</summary>
Even a mutable ConfigMap change never updates env vars of running
containers. Point the Deployment's envFrom at the new name and let
the rollout recreate the Pods, then check:
`k -n project-config exec deploy/web -- env | grep DB_HOST`.
</details>
