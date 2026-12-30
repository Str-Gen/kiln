# F277–F280 · Typed attributes in byte grammars

[Contracts](../parse-attributes.md) · [Boost fixtures](../references.md#boostparser-attributes) · [Verification](verification.md)

## Result formation

On success the output has the grammar's static shape. A mismatch
can unwind a sequence holding several move-only attributes. Giving
each child a typed Optional slot keeps partially built tuples private
and lets the compiler destroy exactly the initialized prefix. The
test suite checks drops, ordered projections, nested optionals,
empty matches, retry at the original cursor and a late whole-input
mismatch. Three negative probes cover misuse of the public generics.

Boost.Parser agreed on 9,100 range decisions, 19,531 ordered choices,
19,531 optional sequences and 16,384 bounded repetitions. These
checks cover attribute contents and successful positions. Error
selection and move-only lifetimes have separate native tests.

At `31459c9` AMD passed 1,507 unique exports, 776 runners
(3,278 tests), 774 examples, ten package and export checks,
75 portability jobs and 285 driver builds. See
`profiling/blue0/dec29/w70/`. Intel passed all four pairs, build
and packaged examples on the same revision.

## Scanning before collecting

A raw capture of a single byte range or set has no decoder effects.
The grouped implementation first finds the end and checks the lower
bound, then allocates space for known unit ranges. The scalar path
grows the list during recognition. Other child rules must retain
their calls, so the sequence workload below uses only width one.

Run the [driver](../../benchmarks/parse_attributes.mojo) following
the [attribute timing procedure](../references.md#attribute-timing-procedure).
Values are median ± MAD in microseconds per parse for 65,539
digits or records over 21 samples. All checksums and repetition
counts agreed.

| Input | AMD scalar | AMD 32 | AMD 64 | AMD Boost | Intel scalar | Intel 32 | Intel 64 | Intel Boost |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Digit ranges | 132±0.96 | 19.1±0.05 | 18.8±0.05 | 414±4.3 | 158±0.58 | 21.3±0.2 | 19.8±0.08 | 630±5 |
| One digit short | 131±0.56 | 0.751±0.01 | 0.521±0.01 | 414±7.3 | 158±0.35 | 0.966±0.02 | 0.87±0.01 | 630±5.3 |
| Explicit digit set | 180±0.76 | 22±0.05 | 21.5±0.05 | 426±7.3 | 382±0.97 | 21.8±0.2 | 20.2±0.13 | 659±5.8 |
| One whole span | 12.2±0.02 | 0.731±0.01 | 0.501±0.02 | 79.5±0.05 | 8.91±0.05 | 0.958±0.03 | 0.867±0.005 | 51.6±0.01 |
| Tuple records | 344±1.4 | — | — | 554±6 | 607±1.6 | — | — | 739±4.1 |

The largest reduction came on late failure, which discards no
list in the grouped path. These comparisons combine scanning and
allocation changes. Short successful whole spans favor the scalar
recognizer. For seven digits, scalar and width 32 took 2.45±0.002
and 6.27±0.02 ns on AMD, 5.08±0.55 and 10.9±1.7 ns on Intel.
Only request individual ranges when their positions are useful.

| Host and binary | Build s | Build KiB | Text bytes | Runtime KiB |
|---|---:|---:|---:|---:|
| AMD Mojo | 3.11 | 355952 | 59137 | 27392 |
| AMD Boost | 1.59 | 351156 | 45979 | 14844 |
| Intel Mojo | 6.08 | 380500 | 60486 | 35984 |
| Intel Boost | 3.00 | 396564 | 43592 | 17024 |

Reduced runs counted 127 and 239 aligned requests for one and
two repetitions respectively on each CPU. This includes all modes
and driver setup. See `profiling/F280/{amd,intel}/trial1`.
