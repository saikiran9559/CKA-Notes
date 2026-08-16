# Exam cheatsheet

Run at exam start:

```sh
export do="--dry-run=client -o yaml"
export now="--force --grace-period=0"
```

`k` is already aliased to kubectl in the exam terminal. Always run the
context-switch command given at the top of each question first.

## Imperative skeletons

```sh
k run web --image=nginx $do > pod.yaml
k create deploy web --image=nginx --replicas=3 $do > deploy.yaml
k expose deploy web --port=80 --target-port=8080 $do > svc.yaml
k create cm app-config --from-literal=k=v $do
k create secret generic app-secret --from-literal=k=v $do
```

## Discovery instead of docs

```sh
k explain deploy.spec.strategy
k api-resources | grep -i <thing>
```

(fill in while drilling)
