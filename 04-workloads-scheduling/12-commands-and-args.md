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
