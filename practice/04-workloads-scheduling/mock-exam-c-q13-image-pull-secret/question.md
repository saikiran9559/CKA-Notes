# Q13: Wire up a private registry

**Domain:** Workloads / Cluster Architecture | **Weight:** 5% | **Time:** ~8 min
**Quick Reference:** [Pull an Image from a Private Registry](https://kubernetes.io/docs/tasks/configure-pod-container/pull-image-private-registry/) | [Add ImagePullSecrets to a service account](https://kubernetes.io/docs/tasks/configure-pod-container/configure-service-account/#add-imagepullsecrets-to-a-service-account)

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Project Registry will pull images from the company registry
`registry.example.com` (the registry itself is offline today, so
image pulls will fail; you are graded on the correct WIRING, not a
successful pull).

1. In Namespace `project-registry` create a docker-registry Secret
   `regcred`: server `registry.example.com`, username `ci-bot`,
   password `S3cr3t-CI-2026`, email `ci@example.com`
2. Attach it to the Namespace's `default` ServiceAccount as an
   imagePullSecret, so EVERY pod in the namespace inherits it
3. Create Deployment `private-app` (1 replica, image
   `registry.example.com/team/app:1.0`) WITHOUT putting
   imagePullSecrets into the pod template: it must inherit the
   secret from the ServiceAccount. The pod will sit in
   ErrImagePull/ImagePullBackOff; that is expected.

## Acceptance criteria

- [ ] `regcred` is type kubernetes.io/dockerconfigjson with the dictated credentials
- [ ] default SA of the namespace lists regcred under imagePullSecrets
- [ ] private-app pod INHERITED the secret (visible in pod.spec) without it being in the Deployment template

## Hints

<details><summary>Hint 1: the two commands</summary>
`k -n project-registry create secret docker-registry regcred
--docker-server=... --docker-username=... --docker-password=... --docker-email=...`
then
`k -n project-registry patch sa default -p '{"imagePullSecrets":[{"name":"regcred"}]}'`.
</details>

<details><summary>Hint 2: how inheritance shows</summary>
Pods created AFTER the SA change show
`spec.imagePullSecrets: [{name: regcred}]` even though the
Deployment template has none; the admission layer copies it from
the ServiceAccount. If your pod predates the patch, roll it
(delete the pod).
</details>
