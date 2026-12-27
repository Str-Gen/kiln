# F169–F172 · Generation, substitution and indexed views

[Guide](../substitution.md) · [Reference cases](../references.md#boostiterator-and-boostrange-substitution) · [Benchmark](../../benchmarks/substitution.mojo)

## Traversal invariants

Generation checks for zero before decrementing the remaining count.
Only a successful pull calls the generator. The replacement iterator
holds a source, condition and replacement. Every successful pull from
the source produces precisely one output. After exhaustion a flag
prevents re-entry even if the underlying iterator might resume.
`collect()` relies on bounds only for its initial allocation.

The view owns all validated indices and holds a span over the original
records. A logical offset i always maps to the checked source cell
at order[i]. A write through an alias can change that record while
leaving the order intact. Iteration advances the order cursor once per
output. A separate copyable-element wrapper supports iterator consumers
such as the existing prefix scans.

## Evidence

Boost and Kiln agreed on all 2,041,094 values excluding record IDs and
lengths. The 4,096 cases cover 393,122 generated values, two substitutions
of each, 464,510 indexed writes, final source arrays and generator states.
The full text outputs matched byte for byte.

Native tests compare `std.iter.map` directly and check all packed widths,
short drains, reversed strides, invalid offsets, equality with signed
zeros and NaNs, repeated exhaustion and move-only lifetimes. Compile
probes reject a throwing generator, immutable writes and two uses
after resizing the backing list.

## Measurements

Median microseconds per operation at 65,539 elements on an AMD
Threadripper PRO 9955WX, CPU 3. Use three runs with two warmups and
seven timed samples per run at each of five lengths. Generation and
indexed traversal sum the values. Both replacement rows produce
and release a fresh contiguous array. The repeated indexed traversal
uses a previously checked plan. Boost uses permutation iterators over
the same input order.

| Operation | Boost | First scalar | Final scalar | Packed width 64 |
|---|---:|---:|---:|---:|
| Generate and sum | 56.59 | 50.55 | 50.61 | — |
| Replace equal values | 3.06 | 50.86 | 18.84 | 2.48 |
| Replace negatives | 2.97 | 42.17 | 18.80 | 2.43 |
| Indexed sum | 27.91 | 29.33 | 29.19 | — |

Inlining the pull and reserving from the remaining lower bound reduced
scalar collection costs. Pure lane policies can additionally use the
existing contiguous bulk drain. The benchmark checksums agreed across
3,465 observations. The scalar callback path still costs more than
Boost's random-access range copy. A scalar generator with dependent
state cannot be advanced independently across lanes. The indexed
traversal does not assume distinct, contiguous offsets.
