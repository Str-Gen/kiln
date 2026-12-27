# F109–F112 · SI quantities

[API](../si-units.md) · [Boost setup](../references.md#boostunits) · [Driver](../../benchmarks/si_units.mojo)

## Static dimensions

Orders on each base unit add under multiplication and subtract
under division. An integer power multiplies all orders. Root
division is only permitted if each remainder is zero. The
compiler can leave expressions such as 3 // 3 unfolded in a
return type. An identity constructor checks the actual seven
integers at compile time before allowing the assignment. A
`Float64` is the only stored field. There is no runtime type
dictionary. The `SI` names cover frequent dimensions. A separate
absolute temperature type restricts the available operations.

The native suite uses direct arithmetic and `std.math` powers,
roots, exponents and adjacent representable numbers. It checks all
seven coordinates, type identities through multiplication, division,
power and root, input preservation, the scalar storage size, an
application quantity and temperature fixed points. No matching
static units system was found in the pinned standard library.
Twelve separate builds rejected mixed dimensions, mismatched
scales, bad exponents, a nonintegral dimension, an invalid
quantity policy and invalid temperature arithmetic.

## Scale conversion

Write each nonzero finite operand as a positive integer significand
times a power of two and keep the sign separately. Reuse the
package's exact product decomposition, including subnormals.
For x times a divided by b, the significand product has at most
106 bits. The denominator needs at most 53 bits. Leading bit
positions and a single comparison locate the result's leading bit.
Below exponent −1075 the result must round to zero. Above 1023
it overflows. At the two boundaries exact rounding decides.

Align for a 53-bit quotient or the coarser subnormal grid. Each
shifted operand fits within 107 bits. Divide once and apply the
same exact `RoundEven` remainder rule as [tick conversion](../civil-time.md).
The final significand carry can change the stored exponent.
Identity and unit scales bypass the general division. Stored
factors are binary64 values. The checks include normal and
subnormal grid ties. Across 71,680 inputs, 55,782 nonzero finite
results, 9,680 underflows and 6,218 overflows agreed with the
180-bit nearest-neighbor test.

## Measurements

On a pinned Threadripper PRO 9955WX logical CPU, use Mojo 1.3.0
(`421b1046`), release defaults and g++ 13.3 C++20 with
`-O3 -march=x86-64-v3 -ffp-contract=off -DNDEBUG`. Use two
warmups and seven samples per process in each of three processes.
Repeat max(2,16384//n) times and consume the sum of result bit
patterns. All 945 checksums matched at 7, 257 and 4,099 rows.
Times are median ± MAD in ns per 4,099 rows.

| Operation | Initial | Final | Boost |
|---|---:|---:|---:|
| Add and scale lengths | 7,642 ± 3 | 7,642 ± 3 | 467 ± 0 |
| Force from mass, length and squared time | 48,249 ± 210 | 12,923 ± 17 | 764 ± 0 |
| Kilometres to centimetres | 47,609 ± 40 | 47,952 ± 20 | 381 ± 0 |
| Celsius to kelvins and add a rise | 4,520 ± 44 | 4,537 ± 17 | 511 ± 3 |
| Kilometres to metres | 4,467 ± 13 | 4,493 ± 37 | 381 ± 0 |

Specializing repeated squaring on the exponent removes a loop for
small fixed powers. The executable text measured 33,945 bytes.
Boost uses static unit factors and unchecked arithmetic. Kiln's
scalar operations check intermediate results and accept dynamic
scales. The timed inputs agree on results, while the error
contracts and available compiler optimizations differ.

## Integration

Eight focused tasks took 3.9 seconds on four workers. Eight
package clients took 4.0 seconds on five. Formatting left 1,378
files unchanged. The package measured 5,182,685 bytes. The lock
stayed unchanged.

All 814 tasks passed in 307.0 seconds on seven workers. The
408 runners covered 1,949 reported cases and three standalone
checks, alongside 406 examples. All thirteen focused cases passed
on generic x86-64. The eight clients and driver compiled for generic
Linux AArch64. Intel and Arm execution are pending. Documentation
checks followed 648 relative links.
