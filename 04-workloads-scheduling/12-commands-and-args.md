# Commands and args (the ENTRYPOINT/CMD mapping)

When it shows up: "run the container with command X", "pass argument
Y", or a pod that exits instantly because the wrong half was
overridden.

## The mapping

| Dockerfile | Pod spec field | Overriding it |
|---|---|---|
| ENTRYPOINT | `command:` | replaces ENTRYPOINT entirely |
| CMD | `args:` | replaces CMD entirely |

Rules of engagement:

- Set `args` only: image's ENTRYPOINT runs with YOUR args (the
  common case).
- Set `command` only: ENTRYPOINT replaced, and the image's CMD is
  IGNORED, not appended.
- Both omitted (default): image's ENTRYPOINT + CMD run as built.

## YAML

```yaml
spec:
  containers:
  - name: <container-name>
    image: <image>
    command: ["sleep"]        # array of STRINGS
    args: ["4800"]            # "4800" quoted; bare 4800 is a number
                              # and fails: cannot unmarshal number
```

## Imperative (the -- trap)

Everything after `--` goes to the container; the `--command` flag
decides WHICH field it lands in:

```sh
k run <pod-name> --image=<image> $do -- <arg1> <arg2>            # sets args only
k run <pod-name> --image=<image> --command $do -- <cmd> <arg1>   # sets command
```

Forgetting `--command` when the question says "command" is the trap:
the words land in `args` and run against the image's ENTRYPOINT.

## Shell one-liners: the three-item rule

Script contains any of `; | && > $ ( ) * while for` = it needs a
shell, and the array is always EXACTLY three items:

```yaml
command: ["sh", "-c", "the entire script as ONE string"]
```

`sh -c` reads only the next single item as the script; splitting
the script across items silently drops everything after the first.
No shell characters = no sh -c, split on spaces instead
(`["sleep", "4800"]`, numbers always quoted).

Quoting recipe: single quotes outside, no quotes inside
(`'echo $(date) line >> /tmp/f'` needs no escapes). The moment the
script itself needs quotes, switch to the block form, zero escaping:

```yaml
command:
- sh
- -c
- |
  while true; do
    echo "$(date) app line" >> /var/log/app/app.log
    sleep 3
  done
```

Traps and checks:

- `command: ["echo", "$MY_VAR"]` prints the LITERAL `$MY_VAR`;
  expansion is a shell feature, so env vars in commands = sh -c.
- Instant CrashLoop with exit 2/127 after setting a command =
  quoting split the script or typo'd binary; inspect with
  `k get po <pod> -o jsonpath='{.spec.containers[0].command}'`
  and count the items: shell form must be three.
- Generate instead of typing:
  `k run <pod> --image=busybox:1.36 $do --command -- sh -c '<script>' > pod.yaml`
  (terminal single quotes deliver the script as the one string).

## Stock patterns (cover nearly every exam question)

```yaml
command: ["sleep", "3600"]                                        # keep a pod alive
command: ["sh", "-c", "while true; do echo hi >> /tmp/f; sleep 3; done"]  # periodic writer
command: ["sh", "-c", "tail -F /var/log/app/app.log"]             # sidecar log reader
command: ["sh", "-c", "cat /etc/config/key; sleep 3600"]          # print then stay up
command: ["printenv"]                                             # dump env and exit (Job style)
command: ["sh", "-c", "echo $MY_VAR"]                             # env var needs a SHELL to expand
```

More shapes that answer whole questions:

```yaml
# init container: wait until a Service resolves before the app starts
command: ["sh", "-c", "until nslookup myservice; do echo waiting; sleep 2; done"]

# init container: wait until a Service ANSWERS (resolving != serving)
command: ["sh", "-c", "until wget -qO- --timeout=2 http://myservice; do sleep 2; done"]

# connectivity / NetworkPolicy test (timeout stops denied-drop hangs)
command: ["sh", "-c", "wget -qO- --timeout=2 http://<ip-or-svc>; echo exit=$?"]

# DNS debugging pod (then: k logs <pod>)
command: ["sh", "-c", "nslookup kubernetes.default; sleep 3600"]

# Job: do finite work and EXIT 0 (Jobs must end; no while true here)
command: ["sh", "-c", "for i in $(seq 1 10); do echo item $i; done"]

# liveness-probe demo shape from the docs: healthy 30s, then broken
command: ["sh", "-c", "touch /tmp/healthy; sleep 30; rm -f /tmp/healthy; sleep 600"]

# log generator (troubleshooting labs love grepping these)
command: ["sh", "-c", "while true; do echo \"$(date) INFO ok\"; sleep 1; done"]
```

Pairing rules that go with them: while-true shapes belong in pods
and deployments (restartPolicy Always); finite shapes belong in
Jobs (restartPolicy Never/OnFailure), where a while-true means the
Job NEVER completes. The until-loops are the two standard init
containers; the docs page "Init Containers" has the nslookup one
copyable.
