# F133–F136 · Formatting text

[API](../positional-format.md) · [Comparison](../references.md#boostformat-and-boostio) · [Driver](../../benchmarks/positional_format.mojo)

## Position and ownership

The pattern owns a string and pieces consisting of a literal range
and an optional argument number. Parsing checks each digit before
index multiplication. An escaped percent extends the preceding
literal by one ASCII byte. Each piece ends on a UTF-8 boundary.

The standard library supplies `Writable`, `Writer`, strings, spans
and iterator protocols. Rendering arguments before expansion gives
repeated references a single spelling. The string path measures
the pieces then writes into one new buffer. Each byte comes from
one complete UTF-8 source. The writer path emits pieces directly.

For integer fields, the 65-byte scratch covers a minus sign and
all binary digits of the signed minimum. Reuse Kiln's integer
conversion, padding around the sign with ASCII. For quotes, count
both markers before allocating, then escape each one. The scan
reads whole groups with an explicit tail. An escape-free string
needs just one copy between its delimiters.

## Checks

Compare directly with `String.format`, integer spelling and
`String.join` on the common subset. Exercise sparse references,
invalid markers, index overflow, untouched writers on arity errors,
empty substitutions, repeated Unicode and embedded zero bytes.
Check all radices using division, signed minima and output limits.
Compare width one with 8, 16, 32 and 64 on offset string spans
and check every decoded value. Include custom writable elements,
partially consumed iterators and exhausted iterators. Separate
probes reject floating fields and an unsupported quote width.

The Boost panel matched 16,384 complete rows, including 32,768
integer fields and 16,384 decoded strings.

## Measurements

Use the [wave 32 configuration](review-wave32.md#measurements).
Prepare the patterns and quoted inputs outside the timer. Repeat
`%2%:%1%/%%/` with values 123 and `row`. For integers use i−7
with a sign and zero padding to width eight. Quote repeated `a`
or repetitions of the seven bytes for lambda, colon, a, backslash,
b and double quote. Join the integers with comma and space.
The 1,680 checksums agreed. Times are median ± median absolute
deviation in ns for 1,027 repetitions.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Prepared positional pattern | 19,169 ± 95 | 5,948 ± 19 | 94,328 ± 268 |
| Padded integers | 15,199 ± 21 | 10,265 ± 6 | 60,606 ± 122 |
| Quote plain bytes | 265 ± 1 | 37 ± 0 | 629 ± 1 |
| Quote escaped bytes | 16,054 ± 26 | 5,138 ± 5 | 3,925 ± 21 |
| Decode escaped bytes | 8,595 ± 89 | 7,814 ± 23 | 30,716 ± 48 |
| Join directly into a string | 9,924 ± 130 | 9,580 ± 18 | 15,842 ± 44 |

Exact allocation cut the initial repeated pattern cost even at
seven repetitions, from 227 to 85 ns. The final scalar quote
scan took 445 ns for plain bytes and 7,902 ns with escapes.
Width 64 helped the long cases. On seven escaped repetitions
the scalar scan took 71 ns and width 64 took 76 ns. Boost was
faster for the long escaped case. The executable had 63,827
text bytes. These measurements include the different string
and stream implementations used for the same output.

## Integration

Eight focused tasks took 4.0 seconds on four workers. Eight package
clients took 3.9 seconds on five. Formatting left 1,441 files
unchanged. The package measured 5,330,733 bytes. The lock stayed
unchanged. All 862 tasks passed in 323.4 seconds with seven workers.
The 432 runners covered 2,023 reported cases and three standalone
checks, alongside 430 examples. Generic x86-64 passed the 13
focused tests. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending.
Documentation checks followed 675 relative links.
