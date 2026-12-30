# F257–F260 · Transferable pairing heap handles

[Contracts](../pairing-handles.md) · [Boost fixtures](../references.md#boostheap-transferable-handles) · [Verification](verification.md)

## Checking identity through a meld

The test model tracks every entry and current owner independently.
Each meld must leave the donor immediately reusable. A transferred
handle still identifies one node even when every priority ties.
Boost agreed on all 9,218 insertion, meld and drain observations,
4,353 priority changes and drain observations, 4,112 erasures and
7,157 live projection and clear observations. Only Kiln receives
expired or foreign handles. Native tests additionally count drops
and check a long chain, a wide tree, a moved heap and failed reads.

At `489ef0f` AMD passed 1,474 unique exports, 756 runners (3,213
tests), 754 examples, ten package and export checks, 62 portability
jobs and 280 optimized drivers. After the change below, `dad2ed0`
passed the same package and portability checks. Intel passed the
four focused pairs, build and packaged examples on both revisions.
See `profiling/blue0/dec29/{w65,w65opt}/`.

## Borrowing owner identities

After a successful weak upgrade, the node retains a strong path
to the owner root. Borrow each parent on that path. This avoids
incrementing and decrementing its reference count at every step.
The union rank bounds the depth even if a node has moved between
many heaps.

Run the [driver](../../benchmarks/pairing_handles.mojo) and follow
the [timing procedure](../references.md#pairing-handle-timing-procedure).
Alternate old and new binaries for four rounds and run Boost once
per round. Discard round one. All checksums and repetition counts
matched. The table gives median ± MAD at 65,539 entries. The
first three rows use microseconds per whole heap. The remaining
rows use nanoseconds per operation or stated sequence.

| Work | AMD Kiln / Boost | Intel Kiln / Boost |
|---|---:|---:|
| Build and drop | 3,760±3.6 / 1,300±8.6 | 10,500±39 / 1,700±77 |
| Build and drain | 19,800±14 / 11,900±72 | 55,200±130 / 24,200±310 |
| Read every handle | 527±0.29 / 27.5±0.13 | 1,410±9.1 / 161±9.1 |
| Move to empty heap and back | 4.80±0.002 / 0.878±0.0002 | 10.9±0.44 / 1.78±0.05 |
| Push, meld, pop | 71.7±0.19 / 8.48±0.05 | 215±1.7 / 14.9±0.62 |
| Change priority and restore | 66.3±0.55 / 4.08±0.04 | 186±0.17 / 8.71±0.4 |
| Erase and push | 76.5±0.31 / 8.24±0.03 | 207±0.06 / 12.1±1.2 |

The original reads took 1,310±0.27 µs on AMD and 3,440±8.8 µs
on Intel. Paired updates took 84.2±0.05 and 233±0.46 ns. At
seven entries the revised reads cost 56.3±0.05 and 148±0.13 ns
for all seven. Boost directly dereferences known-live handles.
Kiln pays for expiration, ownership checks and reference counting.
For plain build and drain the pinned BinaryHeap took 1,900±1.7
and 3,470±28 µs at 65,539 entries. Prefer that simpler storage
when independent handles and fast melds are unnecessary.

| Host | Revised build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 2.68 / 0.82 | 57,659 / 17,255 | 20,736 / 11,776 |
| Intel | 5.04 / 1.46 | 58,406 / 17,189 | 27,792 / 13,720 |

The Mojo driver includes BinaryHeap. Its text shrank by 295 and
227 bytes. One and two repetitions of the reduced workload gave
1,390 and 2,107 aligned allocations on both hosts and revisions.
See `profiling/F260/{amd,intel}/{trial1,trial2}/` and the
`paired1` subdirectories.
