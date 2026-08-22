# Multiple schedulers and scheduler profiles

When it shows up: "deploy a second scheduler and make pod X use it",
"which scheduler placed this pod", or a pod Pending forever because
its schedulerName points at nothing. Pure exam material; almost
nobody runs custom schedulers day to day.

## Pointing a pod at a scheduler

One field, under pod `spec`:

```yaml
spec:
  schedulerName: <scheduler-name>   # default when omitted: default-scheduler
```

The trap: if `<scheduler-name>` does not match any running scheduler,
the pod sits Pending FOREVER with no error event, nobody is
responsible for it. A misspelled schedulerName looks identical to a
broken scheduler.

## Deploying a second scheduler

Modern form (what labs use): run kube-scheduler again, as a pod or
deployment, pointing at its own config file that names the scheduler:

```yaml
apiVersion: kubescheduler.config.k8s.io/v1
kind: KubeSchedulerConfiguration
profiles:
- schedulerName: <scheduler-name>
leaderElection:
  leaderElect: false        # default true; false for a single-copy scheduler
```

The scheduler container mounts this file and runs with
`--config=<path>`. As a deployment it also needs a ServiceAccount
with scheduler RBAC; labs usually hand you those pieces, the part
tested is wiring config file, --config flag, and schedulerName
together.

## Which scheduler placed a pod (verification)

```sh
k get events -o wide                  # SOURCE column names the scheduler
k describe po <pod-name>              # "Successfully assigned ... " event
```

If the pod is Pending: check the schedulerName spelling first, then
whether the named scheduler pod is Running.

## Scheduler profiles: many schedulers, one binary

Instead of running a second binary, ONE kube-scheduler can host
multiple profiles, each acting as a separate scheduler name with its
own plugin tuning:

```yaml
apiVersion: kubescheduler.config.k8s.io/v1
kind: KubeSchedulerConfiguration
profiles:
- schedulerName: default-scheduler
- schedulerName: <scheduler-name>
  plugins:
    score:
      disabled:
      - name: '*'
      enabled:
      - name: NodeResourcesFit
```

Exam-level takeaways: pods still select a profile via
`schedulerName`; plugins hook into named phases (queueSort, filter,
score, bind among them) and can be enabled/disabled per profile; and
profiles beat separate binaries because there is no extra process to
run or fight over leader election.
