# F245–F248 · Owning circular buffers

[Contracts](../pointer-ring.md) · [Boost cases](../references.md#boost-owning-circular-buffers) · [Verification](verification.md)

## Ownership across edits

Both value and pointer rings rotate by moving the head when full
and transferring the shorter run through the gap otherwise. Tests
count moves, payload drops and clone calls. They check stable object
addresses, compare against Deque, exercise zero capacity and verify
destruction of partial results on failed clones.

During transfer a conditional expression producing an optional owner
led to premature release when taking the owner on Mojo 1.3.0. The
[workaround](../pointer-ring.md#taking-an-optional-owner-on-mojo-130)
uses explicit compile-time branches. The standard library reproducer
is in `experiments/F246/tests/branch.mojo` and the diagnostic in
`profiling/blue0/dec29/246-branch-sanitize.log`. The library tests
passed under AddressSanitizer after the fix.

The Boost comparisons matched 21,000 edit states, 8,640 transfers,
19,448 rotations on both ring types and 5,851 cloned contents.
Compare clone capacity separately. Kiln retains the original capacity
and Boost PtrContainer constructs a ring sized to the live range.

At `30d13a2` AMD passed 1,468 unique exports, 744 runners (3,179
tests), 742 examples, ten package and export checks, 55 portability
jobs and 277 optimized drivers. Intel passed the four focused pairs
and the value circular buffer, build and packaged examples. See
`profiling/blue0/dec29/w62/`.

## Costs with separate payload allocations

Run the [driver](../../benchmarks/pointer_ring.mojo) with the
[timing procedure](../references.md#pointer-ring-timing-procedure).
Each row shows median ± MAD per operation at 65,539 elements,
including both directions for transfers. The full and partial
rotation cases carry state across samples. Check each sample at
its actual rotation phase. All 3,150 checksums agreed over both hosts.

| Operation | AMD Kiln / Boost | Intel Kiln / Boost |
|---|---:|---:|
| Build and drop, µs | 1,220±11 / 970±1.2 | 1,090±5.3 / 1,040±12 |
| Rotate full, ns | 2.63±0.0064 / 2.24±0.0066 | 2.29±0.02 / 3.97±0.03 |
| Rotate with three free slots, µs | 20.5±0.061 / 15.2±0.012 | 19.3±0.051 / 15.8±0.064 |
| Clone and drop, µs | 1,250±12 / 1,020±3.1 | 1,120±15 / 1,140±6.1 |
| Transfer all into equal capacity, ns | 12.8±0.018 / 4.06±0.029 | 12.5±0.085 / 12.3±0.064 |
| Cycle through 65,540 evictions, µs | 38.1±0.13 / 48.6±0.03 | 41.4±0.05 / 67.3±0.41 |
| Transfer half, µs | 35.7±0.49 / 45.4±0.055 | 27.6±0.12 / 72.2±0.31 |

On these hosts the pinned Deque of owners rotated with spare slots
in 8.37±0.02 and 5.97±0.0097 µs respectively. While the full-ring
head update has constant cost, partial rotation moves 21,846 slots.
With seven owners the half transfer cost 14±0.27 / 4.69±0.017 ns
on AMD and 14.4±1.3 / 7.81±0.37 ns on Intel. The large transfer
results do not generalize to small rings.

| Host | Build seconds Kiln / Boost | Text bytes | Peak run KiB |
|---|---:|---:|---:|
| AMD | 2.73 / 0.80 | 71,821 / 21,254 | 19,456 / 19,812 |
| Intel | 5.16 / 1.53 | 72,421 / 20,076 | 25,584 / 20,180 |

For the allocation probe retain sizes through 257, use one sample
without warmup and force one and two repetitions for each mode.
Both hosts gave 2,665 and 3,332 Mojo aligned allocations respectively,
667 additional calls across this workload. See
`profiling/F248/{amd,intel}/trial1/`.
