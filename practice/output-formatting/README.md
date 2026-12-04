# Output formatting practice scenarios

Drills for the "free points, fiddly syntax" question family:
custom-columns, jsonpath, --sort-by, -o name, and label filters,
always ending in a dictated answer file. Built for any KillerCoda
kubeadm playground (1-node fine). Pairs with the cheatsheet's
"Output filtering and formatting" section.

Run order per scenario: `lab.sh setup` -> `question.md` (timed) ->
`lab.sh verify` (exit 0 = pass) -> `solution.sh` if stuck ->
`lab.sh cleanup`.

| # | Scenario | Drills | Time |
|---|---|---|---|
| 01 | dictated-files | produce 4 files in exact formats (names, table, jsonpath, sort-by) | 10 min |
| 02 | find-the-fact | hunt facts across namespaces into answer files | 8 min |
| 03 | jsonpath-range | range loops, literal separators, filter expressions | 12 min |

The graders compare file CONTENT byte-for-byte the way exam graders
do; a stray header or pod/ prefix fails the check. That is the
point.
