# F233–F236 · Immutable JSON edits

[Contract and invariants](../json-edits.md) · [Boost cases](../references.md#boostjson-document-edits) · [Verification](verification.md)

## Checking complete snapshots

Each test builds the expected document separately and compares
serialization, preorder indices, direct child lists and key lookup.
The native suite keeps a serializer on an original document, uses a
document as its own input, checks exact number lexemes and distinguishes
preserved duplicate names from absent members.

- F233 replaces existing subtrees, including the root. All 17,160
  Boost.JSON replacements matched. A 4,096-level document nested
  inside itself retained all 8,192 array levels.
- F234 appends a new name only after the parent and key pass validation.
  All 3,906 Boost insertion and duplicate checks matched.
- F235 inserts at each boundary or appends with a dash. Native tests
  compare List insertion and check offsets in multibyte pointers. All
  8,840 serialized trees agreed.
- F236 removes subtrees and preserves sibling order. Check insertion
  followed by removal, missing keys and ambiguous names. All 6,370
  stable erases matched.

At `e39c2b6`, AMD passed 1,456 unique exports, 732 runners (3,141
tests), 730 examples, ten package and export checks, 51 portability
jobs and 274 optimized drivers. Intel passed the four pairs, existing
JSON tests and examples, build and packaged examples. See
`profiling/blue0/dec29/w59/`. After the table change at `1339cc6`,
all 36,276 Boost trees agreed again. AMD passed 29 package tests and
Intel passed 22 focused tests, examples, build and package consumers.
Wave 60 includes the new representation and transition test.

## Storage for a single key

The [driver](../../benchmarks/json_edits.mojo) and
[procedure](../references.md#json-edit-timing-procedure) use rows
with one member. Previously even such rows used a separate dictionary.
The new layout compares the first name directly and creates a table
only when a second key arrives. The first entry must be in that table
before checking the new key for duplication. On rebuild the destination
child count is already known, so a table is allocated only when needed.

Times are median ± MAD microseconds per owned result at 4,099 rows.
Alternate original and revised binaries each round and run Boost last.
Discard the first round, retain three with the standard warmups. All
24 workloads agreed on checksums across both builds, hosts and Boost.

| Stage | AMD original / revised / Boost | Intel original / revised / Boost |
|---|---:|---:|
| Parse | 570±7 / 263±0.9 / 193±0.7 | 746±8 / 394±5 / 159±2 |
| Copy | 273±2 / 70.5±1.2 / 158±0.6 | 272±7 / 67.5±1.1 / 128±2 |
| Replace | 353±0.4 / 120±0.8 / 158±0.6 | 365±4 / 136±0.8 / 127±2 |
| Insert member | 352±0.4 / 120±0.2 / 158±0.8 | 360±4 / 142±3 / 128±3 |
| Insert element | 352±0.8 / 120±0.2 / 160±0.3 | 359±4 / 136±3 / 132±2 |
| Erase | 351±0.4 / 119±0.3 / 159±0.5 | 359±6 / 137±2 / 127±2 |

The revised replacement processes about 34 million rows/s on AMD and
30 million on Intel. Parsing still takes longer than Boost on both.
The snapshot design copies survivors and their keys, so a local change
still takes work proportional to the retained document. The gains here
depend on the prevalence of one-key objects.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 3.93 / 5.39 | 139,065 / 434,662 | 15,360 / 12,032 |
| Intel | 7.53 / 13.93 | 139,160 / 452,528 | 23,820 / 13,756 |

For aligned allocation counts keep sizes 1, 17 and 257, no warmup,
one sample. One and two repetitions gave 8,320 and 15,354 allocations
before the change and 2,435 and 4,436 afterward on each CPU. Subtracting
the two runs removes setup and gives 7,034 vs 2,001 calls per full
set of operations. See `profiling/F236/{amd,intel}/trial1/` and
`trial2/`, including the two `paired1/` subdirectories.
