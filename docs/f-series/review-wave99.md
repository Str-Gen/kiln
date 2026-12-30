# F393–F396 · Intrusive list order

[Contract](../intrusive.md#f393--reverse-a-list) · [Controls](../references.md#intrusive-list-order) · [Verification](verification.md)

Reverse changes neighbor direction and swaps endpoints. Rotation
walks from the closer end, including for the minimum signed count.
Merge transfers membership on a different group. Sorting uses
the same link operation on adjacent runs of one group. Select the
left node on ties. Both paths preserve addresses and independent
hook orders. Joining pairs of runs on every pass bounds the
worst case while requiring only a fixed number of indices.

Boost.Intrusive agreed on 8,385 reversals, 16,641 rotations,
8,385 merges and 8,256 sorts. The initial AMD archive at
`b85ab6c` passed 1,607 exports, 892 test leaves with 3,678
cases, 890 examples, ten package and export checks, 131
portability jobs and 315 optimized drivers. Intel passed the
focused tests, examples, builds and clients.

## Monotone input

On descending keys natural runs were short. Detect that order
before any edit, then reverse whole equal-key blocks, keeping
their internal order. Both monotone directions now need at most
2n comparisons. The revised `7b14b5e` passed the 8,256 original
and 1,032 additional Boost sorts, native tests, sanitizer,
packaged and generic builds, both Arm object targets and Intel
focus. The next complete AMD wave included this revision.

The [paired procedure](../references.md#intrusive-list-order-timing-procedure)
kept 21 samples per cell. All checksums agreed. Below are medians
± MAD in µs for 65,539 nodes.

| Host and sort input | Original | With descending shortcut | Boost |
|---|---:|---:|---:|
| AMD irregular | 3406±11 | 3395±8.9 | 1313±6.1 |
| AMD sorted | 78.37±0.31 | 79.59±0.73 | 472.6±2.6 |
| AMD descending | 2420±23 | 174.93±0.39 | 432.3±0.91 |
| AMD rotated | 159.84±0.43 | 162.33±0.34 | 477.4±2.4 |
| Intel irregular | 3719±17 | 3717±8.5 | 1703±14 |
| Intel sorted | 71.48±0.31 | 71.99±0.52 | 494.7±3.6 |
| Intel descending | 2924±7.5 | 144.97±0.23 | 626.8±1.9 |
| Intel rotated | 145.61±0.61 | 145.04±0.17 | 501.5±3.7 |

The improvement is concentrated in descending input. The sorted
and rotated medians rose slightly on AMD. Boost remained faster
on irregular sorts, reversals, rotations and merges at this size.
Seven-node reversal takes roughly 20 ns on AMD including the clock
pair. Reduced allocation checks found 28 aligned calls for either
repetition count on each host and revision. They include setup.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.57 | 308952 | 48928 | 13312 |
| AMD Boost | 0.69 | 188284 | 25496 | 11776 |
| Intel Mojo | 4.78 | 340460 | 50285 | 23512 |
| Intel Boost | 1.34 | 211548 | 22455 | 13788 |
