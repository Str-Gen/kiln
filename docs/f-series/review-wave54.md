# F213–F216 · Intrusive AVL multiset

[Contract and invariants](../intrusive-avl.md) · [Boost cases](../references.md#boostintrusive-avl-multiset) · [Verification](verification.md)

## Checking identity through edits

- F213 keeps caller-owned records stationary for a borrowed index's
  lifetime. The empty, overlapping, moved and released bindings have
  separate tests. All 8,385 Boost payload and lifetime rows matched.
- F214 inserts after equivalent keys. The native model checks height,
  parents, balance and rank against a stable sort after each edit.
  Forward and reverse traversals matched all 83,653 Boost prefixes.
- F215 finds both ends of a run with two descents. Tests count
  comparisons and exercise move-only keys. All 49,205 lower and upper
  positions and runs agreed with Boost.
- F216 removes the specified slot even with two children. Every pair
  of insertion and deletion orders on five slots passed with unique
  and duplicate keys. Boost returned the same successor, membership
  and remaining order in 144,000 rows.

At `e9c8585` the AMD archive passed 1,436 unique exports, 712 test
runners (3,069 tests), 710 examples, ten package and export jobs,
42 portability jobs and 269 optimized benchmark builds. After the
repair optimization at `da712d3`, all 15 AVL tests and four examples
passed with the package, and portability checks and Boost comparisons
passed again. Intel passed the four focused pairs, build and packaged
examples on each revision. The [next full run](review-wave55.md)
includes the optimization. Local logs are under
`profiling/blue0/dec29/w54/` and `w54t/`.

## Stopping repair earlier

When a subtree's height stays fixed after repair, its parent sees no
height change. A transplanted successor must **first inherit the old
root's height** for this comparison. Otherwise stopping at a child
could leave the successor with its former leaf height. The revised
code carries this height and checks the updated subtree after any
rotation. It preserves logarithmic worst-case work.

We measured both commits with the [driver](../../benchmarks/intrusive_avl.mojo)
and [procedure](../references.md#intrusive-avl-timing-procedure).
In each of four rounds run both native binaries in alternating order
then Boost. Discard round one. These are median ± MAD milliseconds
per 65,536-record stage, with shuffled insertion. The duplicate case
has eight equivalent keys per group. Removal uses ascending slot IDs.

| Host and stage | Original | Early stop | Boost |
|---|---:|---:|---:|
| AMD unique insert | 8.917 ± 0.072 | 6.411 ± 0.007 | 5.307 ± 0.010 |
| AMD unique ranges | 3.544 ± 0.001 | 3.575 ± 0.002 | 2.062 ± 0.009 |
| AMD unique unlink | 3.119 ± 0.049 | 0.967 ± 0.001 | 0.399 ± 0.002 |
| AMD duplicate insert | 9.700 ± 0.056 | 7.391 ± 0.006 | 5.622 ± 0.018 |
| AMD duplicate unlink | 3.988 ± 0.012 | 1.748 ± 0.002 | 1.029 ± 0.002 |
| Intel unique insert | 18.041 ± 0.063 | 12.603 ± 0.053 | 9.765 ± 0.084 |
| Intel unique ranges | 7.637 ± 0.006 | 7.653 ± 0.015 | 5.447 ± 0.012 |
| Intel unique unlink | 6.590 ± 0.143 | 2.098 ± 0.094 | 0.943 ± 0.005 |
| Intel duplicate insert | 18.618 ± 0.105 | 13.275 ± 0.054 | 9.780 ± 0.110 |
| Intel duplicate unlink | 9.053 ± 0.069 | 4.215 ± 0.019 | 2.761 ± 0.015 |

Early stopping reduced insert and erase time for both shuffled cases
on both machines. Lookup bypasses repair. Boost led these large cases.
With 16 unique records, early-stop unlink took 158 ± 2 ns on AMD
and 132 ± 2 ns on Intel, against Boost's 52 ± 1 and 143 ± 2 ns.
Intel ordered cases varied considerably across runs, so these results
do not establish a general ranking.

The native executable made 24 aligned allocations on each CPU, one
record list and one order list per fixture. Binding and editing use
no separate tree nodes. Build and RSS figures below use `da712d3`.
Raw data is under `profiling/F216/{amd,intel}/trial{1,2}/paired1/`.

| Machine and driver | Build s | Build peak KiB | Text bytes | Run peak KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 2.61 | 329164 | 53588 | 15104 |
| AMD Boost | 0.56 | 181392 | 9003 | 12032 |
| Intel Mojo | 4.89 | 344156 | 54641 | 21452 |
| Intel Boost | 0.91 | 205968 | 9266 | 13700 |
