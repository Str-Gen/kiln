# E145–E148 · Owned integers

[API](../big-integer.md) · [Comparison](../references.md#boostmultiprecision-integer-arithmetic) · [Driver](../../benchmarks/big_integer.mojo)

## Representation and bounds

The pinned standard library supplies `List`, 32-, 64- and 128-bit
integers, `StringSpan` and integer formatting. The existing private
natural in [decimal conversion](../decimal.md) has a fixed capacity
derived from binary64 rounding. Keep that bound local. `BigInt` owns
a dynamically sized list of low-first 32-bit words. The most
significant word is nonzero. Empty magnitude always clears the sign.
Signed addition selects magnitude addition or a larger-minus-smaller
subtraction. The borrow comes from bit 63 of the wrapped difference
between 32-bit digits and the incoming borrow.

Products now use Karatsuba and a modular transform for long factors,
so the multiplication timings below describe the replaced schoolbook code.
Text longer than a few hundred words is converted in halves. Shorter text,
as timed below, still uses these loops.

For radix B, a product plus the existing digit and carry is at most
(B−1)² + 2(B−1) = B²−1. Use 64-bit intermediates for 32-bit words.
With at least twelve words in both inputs, combine pairs explicitly
into 64-bit digits and use 128-bit intermediates. Neither algorithm
requires specific machine byte order or alignment. The serial carry
chain limits independent SIMD work.

Input in a power-of-two base packs groups of one to five bits at
a time. The other radices use whole groups and multiply-add. The
decimal path handles up to 19 digits with a single unsigned word.
Longer values multiply the running magnitude by 10¹⁹ and add the
next group. Decimal output reverses the roles of the bases. With
a carry below 2⁶⁴ and a group below 10¹⁹, each numerator fits in
128 bits. The remainder is the next decimal group and the quotient
is the next carry. Other nonbinary bases use repeated word division.

## Evidence

Check machine boundaries and 4,096 signed pairs against native
arithmetic. Exercise carry and borrow through 1,024 bits, long
all-one products, byte-polynomial reconstruction, full-width
`UInt128` products and every radix from 2 through 36. Include a
50! fixture, malformed long groups, zero, signed minimum, offsets
and independent copies. The separate Boost panel matched 8,192
complete rows. The largest product had 13,328 bits.

## Measurements

On a pinned Threadripper PRO 9955WX logical CPU use Mojo 1.3.0
(`421b1046`), release defaults with `--fp-mode contract=off`, and
g++ 13.3 C++20 with `-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`.
Feed bytes (33 + 17i) mod 256 in opposite orders as inputs.
Time three processes with two warmups and seven measured batches
at 7, 65, 257 and 1,027 bytes. Each batch creates observable owned
results. All 1,512 checksums agreed across two native builds and
Boost. Median ± median absolute deviation in ns at 1,027 bytes.

| Operation | Initial Kiln | Final Kiln | Boost |
|---|---:|---:|---:|
| Add | 173 ± 1 | 169 ± 3 | 53 ± 1 |
| Multiply | 38,178 ± 29 | 10,768 ± 11 | 4,829 ± 4 |
| Parse decimal | 16,011 ± 23 | 5,031 ± 7 | 5,376 ± 8 |
| Write decimal | 219,047 ± 4,061 | 43,587 ± 60 | 37,815 ± 98 |
| Import bytes | 506 ± 1 | 481 ± 1 | 870 ± 2 |
| Export bytes | 469 ± 1 | 463 ± 2 | 969 ± 1 |

Grouping decimal output into 19 digits at a time replaced repeated
single-word division. Delegating small decimal writes to the
standard formatter reduced the 7-byte case from 228 ns to 31 ns.
The 7-byte addition still took 14 ns against Boost's 4 ns. Short
inputs pay for owned dynamic storage. The final executable text
measured 65,927 bytes.

## Integration

Eight focused tasks took 4.3 seconds on four workers. Eight
package clients took 4.1 seconds on five. Formatting left 1,408
files unchanged. The package measured 5,436,332 bytes. The lock
stayed unchanged.

All 822 tasks passed in 321.6 seconds with seven workers. The
412 test runners reported 2,008 passing cases and three successful
standalone runners. All 410 examples passed. Generic x86-64 passed
the 13 focused tests. The eight clients and benchmark compiled for
generic AArch64 without execution. Link checks covered 627 relative
links. Intel and Arm execution are pending.
