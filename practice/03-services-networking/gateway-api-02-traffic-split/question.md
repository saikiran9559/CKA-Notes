# Scenario 02: Canary traffic split with HTTPRoute

**Domain:** gateway-api | **Difficulty:** Medium-Hard | **Time:** ~10 min

## Setup

```bash
bash lab.sh setup
```

Wait for: `Environment ready. Start your timer!`

## Task

Namespace `canary` has a Gateway `shop-gw` (given) and two versions
of an app: Services `shop-v1` and `shop-v2`, both on port 80. The
team wants a canary rollout through the Gateway API:

Create an HTTPRoute named `shop-route` in namespace `canary`:

1. Attached to `shop-gw`.
2. One rule matching path prefix `/shop` that splits traffic:
   `shop-v1` gets weight `90`, `shop-v2` gets weight `10`.

Do not modify the Gateway or the Services.

## Acceptance criteria

- [ ] shop-route attached to shop-gw
- [ ] single rule, PathPrefix /shop
- [ ] two backendRefs in ONE rule: shop-v1 weight 90, shop-v2
      weight 10 (two rules with one backend each is NOT a split)

## Hints

<details><summary>Hint 1: where splitting lives</summary>
Weights are per-backendRef INSIDE one rule's backendRefs list. Two
separate rules would be path routing, not a split; a split is one
rule, many weighted backends.
</details>

<details><summary>Hint 2: the shape</summary>

```yaml
  rules:
  - matches: [...path...]
    backendRefs:
    - name: ...
      port: 80
      weight: 90
    - name: ...
      port: 80
      weight: 10
```

Weights are relative, not percentages; 9 and 1 would behave the
same. The task dictates 90/10, so write 90/10.
</details>
