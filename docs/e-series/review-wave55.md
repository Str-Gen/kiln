# E217–E220 · Reproducible word streams

[API](../random-words.md) · [Panel](../references.md#boostrandom-word-streams) · [Driver](../../benchmarks/random_words.mojo)

## State and lanes

Arithmetic wraps modulo 2⁶⁴. SplitMix64 advances by a fixed
increment g = 0x9E3779B97F4A7C15. Each output mixes the incremented
counter. After n draws the state is s + ng, so a packed fill
mixes s + g through s + width·g and advances once per full block.
The scalar tail draws only the remainder.

Four consecutive mixed words initialize (a,b,c,d) in each lane.
Writing R for a left bit rotation, plus-plus returns R(a+d,23)+a,
star-star returns 9R(5b,7) and the double uses the top 53 bits of
a+d multiplied by 2⁻⁵³. All those integers are exactly representable.
The pinned standard library supplies `rotate_bits_left` and uses
the same conversion in its property-test helper. That helper gets
its source words from a different generator.

Let p = c xor a and q = d xor b. The next state is
(a xor q, b xor p, p xor (b << 17), R(q,45)). There are no
horizontal operations on state. The scalar word interface selects
one transform only when there is exactly one lane.

## Verification

A separate integer recurrence checked 269,632 reference fields.
All 1,078,528 native comparisons with Boost matched exactly, including
the integer numerators of the doubles. Native tests cover wraparound
discard, cloned state, switching transforms, zero-length writes and
both sides of partial fills. Four compile probes reject unsupported
widths, a floating destination for integer draws and a multi-lane
source passed to a scalar word consumer.

## Timing

Median microseconds over 4,099 steps on CPU 3 of AMD Threadripper
PRO 9955WX. Each SplitMix64 case fills one stream. Each other case
fills eight streams, grouped by the specified width. Times include
seeding and writing reusable output. Three runs with two warmups
and seven measured batches gave 3,780 matching checksums over
five lengths, two builds and Boost.

| Draw | Boost | Width 1 | Width 2 | Width 4 | Width 8 |
|---|---:|---:|---:|---:|---:|
| SplitMix64 | 1.46 | 2.24 | 1.22 | 0.62 | 0.33 |
| Plus-plus | 18.19 | 18.90 | 15.94 | 7.99 | 4.06 |
| Star-star | 16.68 | 17.91 | 16.94 | 8.48 | 4.19 |
| Double | 24.33 | 17.33 | 16.68 | 8.37 | 4.14 |

The initial scalar star-star loop repeatedly extracted state words
from a packed register and rebuilt it. Forced inlining had little
effect. Four consecutive scalar steps per iteration reduced the
median from 120.98 to 17.91 microseconds. The reference still led
the width-one integer workloads.
