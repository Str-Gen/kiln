# F221–F224 · Property maps

[Contract and invariants](../property-maps.md) · [Boost cases](../references.md#boostpropertymap-adapters) · [Verification](verification.md)

## Checking identity and write routing

- F221 builds an inverse permutation once. The native tests vary
  CSR and input order independently and reject duplicate and missing
  IDs. All 178,880 Boost rows matched.
- F222 borrows a dictionary and guards absent reads. The native tests
  force collisions and check that writes require a mutable origin.
  All 8,192 Boost rows matched.
- F223 calls a fallible transform on present values only. Compare the
  value and invocation count at every step. All 24,768 rows matched.
- F224 resolves the first map before each read or write on the second.
  Check missing intermediate keys, many-to-one keys and the identity
  of the destination changed. All 98,688 rows matched.

AMD at `7b301f6` passed 1,445 unique exports and all 720 test runners
(3,094 tests) and 718 examples against both source and package. Ten
package and export checks, 47 portability jobs and 271 optimized drivers
passed. Intel passed the four pairs, existing vertex property coverage,
build and packaged examples. See `profiling/blue0/dec29/w56/` and
`w56pkg/` for the two AMD runs.

## Reading through two indices

The [procedure](../references.md#property-map-timing-procedure) and
[driver](../../benchmarks/property_maps.mojo) separate checked index
construction from subsequent composed and transformed reads. At
1,048,579 elements the following times are microseconds per complete
pass, median ± MAD. All 50 timing cells per host agreed on checksums.

| Host and order | Build Kiln / Boost | Read Kiln / direct lists / Boost |
|---|---:|---:|
| AMD ordered | 777±3 / 2643±19 | 1043±7 / 1039±4 / 783±1 |
| AMD shuffled | 1122±38 / 3790±12 | 5315±49 / 4538±79 / 4143±89 |
| Intel ordered | 1896±14 / 5890±180 | 1841±28 / 1742±33 / 1758±42 |
| Intel shuffled | 3063±51 / 9031±238 | 5375±377 / 5341±361 / 7562±233 |

At this size Kiln reads about 1,006 million ordered and 197 million
shuffled entries per second on AMD. The direct list model isolates
the cost of following two tables. Its shuffled time also rises sharply.
On Intel the shuffled Kiln and direct medians differ by less than their
sample variation. The construction comparison includes different
allocation and initialization paths. For 17 ordered entries construction
took 38 vs 16 ns on AMD and 90 vs 34 ns on Intel for Kiln vs Boost.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 2.47 / 0.68 | 47,176 / 7,298 | 90,624 / 53,072 |
| Intel | 4.65 / 1.19 | 47,787 / 6,893 | 115,184 / 53,200 |

Both native processes counted 4,878 aligned allocations. These cover
setup, validation and two owned buffers per construction. The compositions
borrow their inputs and require no per-read storage. Find raw data under
`profiling/F224/{amd,intel}/trial1/`.
