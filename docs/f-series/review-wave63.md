# F249–F252 · Hash map batches

[Contracts](../hash-batches.md) · [Boost fixtures](../references.md#boostunordered-hash-batches) · [Verification](verification.md)

## Checking identities and logical contents

Use the pinned Dict for first-wins and last-wins insertion. A
separate model checks every ordered duplicate callback. On merge,
measure copies and keep both representatives of conflicting keys.
Test paged output against the table's own unmodified slot order
and compare sorted copies with the independent model. Boost
unordered_flat_map agreed on 4,500 first-wins inserts, 9,000
conflict-resolution states, 3,200 merges with both maps checked
and 6,400 paged traversals. The cursor comparison also passed
after adding the control-byte scan.

At `8511cf4` AMD passed 1,468 unique exports, 748 runners (3,189
tests), 746 examples, ten package and export checks, 57 portability
jobs and 278 optimized drivers. Intel passed the four focused pairs
plus hash map, probing and retain, build and packaged examples.
At `1893598` both hosts passed the new cursor tests. AMD passed
12 package and export checks and 65 portability jobs over F252–F256.
See `profiling/blue0/dec29/{w63,w64opt}/`.

## Reading one control group at a time

Originally all cursors checked the optional in every slot. Grouped
tables already have an occupancy bit in every control byte. Read
these bits with the same width as the probe and keep unconsumed
bits between pages. This preserves copy order and only loads the
payload slots selected by the mask. Short-table tests read one
entry at a time, including after holes, a cursor copy and a group
whose padding contains a mirrored first slot. A width-one table
retains a scalar scan with no mask or control span in the cursor.

Use the [driver](../../benchmarks/hash_batches.mojo) and the
[timing procedure](../references.md#hash-batch-timing-procedure).
Alternate old and new binaries for four rounds and discard the
first, leaving 21 observations per cell on each host. All counts
and checksums matched. The following times are median ± MAD
microseconds per batch of 65,539 pairs with the mixed digest.

| Batch | AMD scalar / 16 / 64 / Boost | Intel scalar / 16 / 64 / Boost |
|---|---:|---:|
| Build and drop | 2,050±3.9 / 1,710±6.7 / 1,720±4.9 / 1,140±2.5 | 5,030±61 / 4,780±67 / 5,150±210 / 3,530±38 |
| All conflicts | 527±11 / 744±14 / 751±13 / 158±0.56 | 1,030±99 / 1,530±60 / 1,720±120 / 346±4.6 |
| Reassign | 271±2.1 / 540±1 / 548±3 / 160±0.64 | 599±3.6 / 1,040±19 / 1,200±42 / 325±1.9 |
| Merge there and back | 1,780±4.5 / 2,580±7.8 / 2,600±4 / 839±1.7 | 4,360±37 / 5,940±120 / 6,260±160 / 2,480±7.5 |
| Read pages of 31 | 507±1.6 / 187±1.3 / 139±1.8 / 107±0.52 | 1,400±46 / 486±31 / 514±100 / 272±2.8 |

For width 16 the original page traversal took 485±1.5 µs on AMD
and 1,293±30 µs on Intel. The new rates are about 351 and 135
million pairs/s. Dict with its own hash took 106±0.28 and 253±11
µs for those pages. At seven pairs width 16 cost 8.61±0.034 and
8.43±0.11 ns, versus 10.6±0.05 and 24.8±0.5 ns in Boost.

The control layout helps scan occupied entries and can still cost
more on ordinary duplicate probes. With a constant hash and 1,027
keys, a round trip merge cost 849±0.86 / 524±0.42 / 651±1.3 µs
on AMD and 2,500±1.9 / 1,650±16 / 1,360±14 µs on Intel for scalar,
64 and Boost. The width choice remains explicit.

| Host | Revised build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 4.59 / 1.18 | 233,684 / 51,350 | 58,368 / 14,932 |
| Intel | 9.26 / 2.73 | 235,439 / 51,519 | 64,648 / 16,284 |

The driver includes every Kiln width and Dict. Its text grew by
3,888 bytes on AMD and 3,904 on Intel. One and two repetitions of
the reduced workload gave 1,138 and 1,491 aligned allocations
on both hosts and revisions, or 353 additional calls across the
workload. See `profiling/F252/{amd,intel}/{trial1,trial2}/` and
the `paired1` subdirectories.
