# F089–F092 · Whole-field conversion

[API](../field-conversion.md) · [Adapters](../references.md#boostlexicalcast-and-boostconvert) · [Timing driver](../../benchmarks/field_conversion.mojo)

## Contract and comparisons

Keep the input length visible. The standard library provides borrowed
spans, optional values and owned lists. Reuse Kiln's digit groups,
checked prefix parsers, shortest digit selection and ASCII trim.
The additional checks cover both signs, full consumption and byte
positions after trimming. The policy's associated output type also
lets callers supply a nonnumeric converter. Validate all column
ranges before the first user call. A compile probe for each of an
invalid width, a floating integer target and a missing converter
conformance failed as expected.

The external panel included fixed boundaries, malformed exponents,
both zeros and nonfinite tokens. Sweep −400 through 400 with a
leading plus, surrounding whitespace, an extra letter, leading zeros
and plain spelling. Test every byte alone and between `1` and `0`.
Use 8,192 successive states of the generator below as signed 64-bit
integers and as binary64 values, retaining finite values for output.
Test runs of 0 through 1,024 zeros by eights before a one and after
a one with a cancelling exponent.

All 21,192 fields matched an independent full-match byte grammar,
unbounded integer range model and finite real check including
decimal nonzero detection. Boost lexical results agreed on both
signed and unsigned 16- and 64-bit targets and Booleans. Trimmed
recovery, callback counts, optional and throwing retrieval agreed.
Kiln rejected four Boost real successes, `-1e-324`, `nan`, `-inf`
and `Infinity`, by the finite nonzero policy. There were 10,053
differences with the `cnv::charconv` prefix adapter. For example
`+0` fails there and `1.2e+2` produces integer 1. The column tests
use complete fields. All 8,191 finite scientific strings matched
`std::to_chars` byte for byte and parsed back to the original bits.

## Decimal fast path

On the first 17-digit real workload the general integer path cost
649,799 ± 3,236 ns per 2,053 fields. The new [exact 128-bit
path](../decimal.md#rounding-argument) reduces this to 64,771 ± 63 ns.
Check all bits and end positions against the unrestricted algorithm
on 855 native boundary strings and 116,736 additional strings.

For the latter, use a 64-bit state initially 20261226. Multiply by
6364136223846793005 and add 1442695040888963407 modulo 2⁶⁴. Advance
2,048 times per decimal exponent from −28 to 28 inclusive, taking
each state modulo 10¹⁹. Replace the first 64 coefficients per
exponent by successive powers of two starting at one, then the
next 64 by those powers minus one. Append the exponent and an
unconsumed delimiter. Require exact agreement even across ties and
a carry into the next binade.

## Measurements

Pin a logical CPU on a Threadripper PRO 9955WX. Use Mojo 1.3.0
(`421b1046`), default release build, and g++ 13.3 C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Use two warmups
and seven samples in three processes. Each sample repeats
max(2,16384//n) times at n = 19, 257 and 2,053. The driver consumes
values, fallback counts or string lengths and endpoints. All 1,890
checksums agreed including the initial implementation. Medians ±
MAD in ns per batch of 2,053 follow.

| Work | Kiln scalar | Kiln width 16 | C++ reference |
|---|---:|---:|---:|
| Signed 17-digit integer | 31,618 ± 13 | 11,633 ± 4 | 43,697 ± 133 |
| `001` or `-00` | 3,298 ± 1 | — | 2,520 ± 1 |
| Signed 17 digits followed by `e-18` | 64,771 ± 63 | — | 268,413 ± 1,112 |
| Trimmed integer, every seventh missing | 36,069 ± 9 | — | 288,768 ± 620 |
| Column including allocation and validation | 32,805 ± 17 | 13,166 ± 29 | 16,608 ± 136 |
| Scientific strings of (97i−113)/8192 | 143,039 ± 52 | — | 60,717 ± 592 |

Use lexical cast in the first three rows, Convert with lexical cast
and borrowed trimming in the fourth, Convert with charconv in the
fifth and standard scientific conversion to owned strings in the last.
Boolean reads and scientific output remain slower than these references.
Benchmark text measured 81,214 bytes.

A second panel at n = 1,024 + digit count compared widths 1, 8, 16
and 32 for 1, 4, 8, 12 and 17 digits, with 840 matching checksums.
For direct conversion of four digits, scalar took 5,303 ± 4 ns and
width 16 took 5,867 ± 2. At 17 digits the same comparison was
15,771 ± 8 versus 5,888 ± 6. Keep width 1 as the default. Choose a
wider group for known long fields.

## Integration

Ten focused source tasks passed in 6.4 seconds. Formatting left 1,321
files unchanged. The package measured 4,996,723 bytes. All 14 package
clients ran in 8.5 seconds with five workers. The AMD run passed 388
test runners and 386 examples, including 1,889 cases in 385 summaries
and three assertion programs. Generic x86-64 passed 32 focused cases.
The 14 clients and benchmark compiled for generic Linux AArch64.
Intel and ARM execution are pending.
