# F217–F220 · Intrusive hash indices

[Contract and invariants](../intrusive-hash.md) · [Boost cases](../references.md#boostintrusive-hash-indices) · [Verification](verification.md)

## Checking two memberships per record

- F217 claims a fixed record span and gives each hook independent
  bucket heads. All 645 Boost rows for binding and lifetime matched.
- F218 checks duplicates under a constant hash before editing links.
  The native model checks forward and backward links after updates.
  All 12,288 Boost collision rows matched.
- F219 uses one bucket per lookup. Tests compare hits and misses
  with a dictionary and bucket contents with an independent grouping.
  A stale cursor fails to compile. All 90,270 Boost rows matched.
- F220 allocates new heads and relinks from cached hashes. Tests
  count hash calls, retain payload addresses and verify that the
  second index keeps its chain order. All 44,137 Boost rows matched.

At `9b1716b`, AMD passed 1,438 unique exports, 716 test runners
(3,082 tests), 714 examples, ten package and export checks, 44
portability jobs and 270 optimized driver builds. Intel passed the
four pairs, build and packaged examples. Local logs are under
`profiling/blue0/dec29/w55/`.

## Costs by load

The [driver](../../benchmarks/intrusive_hash.mojo) and
[procedure](../references.md#intrusive-hash-timing-procedure)
separate each operation. Results are median ± MAD microseconds per
stage. Load one and eight use 65,536 records. The constant hash
puts all 1,024 records in one chain. Lookups include n hits and n
misses. The pinned dictionary uses its own hash throughout and
serves as a latency reference for this query sequence only.

| Host and case | Insert Kiln / Boost | Lookup Kiln / Boost / Dict | Rehash Kiln / Boost | Unlink Kiln / Boost |
|---|---:|---:|---:|---:|
| AMD load one | 238±2 / 131±1 | 381±2 / 291±5 / 482±1 | 182±1 / 180±3 | 190±2 / 624±11 |
| AMD load eight | 379±1 / 169±1 | 1500±7 / 832±4 / 482±1 | 303±1 / 314±7 | 186±4 / 670±1 |
| AMD constant | 710±0.3 / 407±1 | 2120±1 / 1220±3 / 6.21±0.02 | 2.68±0.01 / 2.53±0.02 | 2.79±0.02 / 4.75±0.01 |
| Intel load one | 258±2 / 339±16 | 363±2 / 644±1 / 633±12 | 232±1 / 494±6 | 322±14 / 1370±2 |
| Intel load eight | 1120±24 / 518±10 | 2830±120 / 2270±16 / 1360±72 | 583±100 / 559±2 | 711±23 / 1390±3 |
| Intel constant | 841±3 / 963±20 | 2500±11 / 2870±9 / 8.56±0.16 | 2.99±0.02 / 5.74±0.47 | 2.95±0.03 / 13.7±0.02 |

At load one the native table processed about 344 million queries
per second on AMD and 361 million on Intel. The higher load slows
lookup on both CPUs. A single chain exposes the quadratic work of
a batch of insertions and misses. Resizing visits the records once.
Unlink by slot uses the stored previous link. The dictionary timings
on Intel varied even across identical lookups, so small inter-host
or inter-stage differences are inconclusive.

Both runs made 8,229 aligned allocations in the native executable.
This includes dictionary fixture growth, initial heads and fresh
heads for each rehash. Each active index needs one head per bucket.
Inserting and looking up records does not allocate new nodes.
Raw data is under `profiling/F220/{amd,intel}/trial1/`.

| Machine and driver | Build s | Build peak KiB | Text bytes | Run peak KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.75 | 339836 | 66935 | 26368 |
| AMD Boost | 0.53 | 182084 | 6567 | 12032 |
| Intel Mojo | 5.11 | 344392 | 67690 | 33940 |
| Intel Boost | 0.89 | 205700 | 6414 | 13700 |
