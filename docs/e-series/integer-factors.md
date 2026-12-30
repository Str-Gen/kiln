# Integer factors

E001 accepts the entire signed 64-bit domain. `gcd_magnitude(a,b)` returns
UInt64, including 2^63 for gcd(Int64.min,0), and zero for two zeros.
`checked_lcm(a,b)` also returns UInt64, returns zero if either input is zero,
and raises if a nonzero result exceeds UInt64.max. Both use values only and
retain no input or mutable state.

Use unsigned magnitudes. Modular negation is defined even for Int64.min.
The [rational arithmetic work](../checked-values.md) changed the shared
factor kernel from Euclidean remainders to binary gcd. Both preserve the
common factor by subtraction (CLRS fourth edition, §31.2). For nonzero
inputs save the smaller count of trailing zeros and remove all powers of
two from both operands. For odd x < y, the gcd of x and y equals that of
x and the odd part of y − x. After an unequal step the sum is at most
x + (y − x)/2 = (x+y)/2. Restore the common power of two at equality.
All intermediate magnitudes fit UInt64. A modular difference and its
negation have the same count of trailing zeros, so either order works.

This gives O(log(max(|a|,|b|)+1)) word operations and O(1) scratch with
no allocations. For nonzero operands reduce x by gcd before multiplication.
The exact result fits iff reduced x <= UInt64.max / y. Zero inputs bypass
division. A separate 12,000-pair native test checks the binary path against
Euclidean remainders including signed minima and common powers of two.

`modular_exponentiation(base, exponent, modulus)` returns the residue in
[0, modulus) by repeated squaring (CLRS fourth edition, §31.6). The base is
a signed 64-bit integer and the other two are UInt64. Products use 128 bits,
so every nonzero modulus works. Modulus zero raises. It takes
O(log(exponent+1)) word operations and constant space.

Pinned std.math.gcd and lcm operate on Int. Their result domain cannot represent
2^63 and the LCM has no checked-result contract. Direct native comparison uses
all small signed pairs [-48,48]^2 with representable results. A separate model
enumerates common divisors and common multiples. Extrema and overflow fixtures
cover the expanded contract. The internal RationalPoint helper accepts positive
signed-128 denominators and is intentionally specialized to that invariant.

Boost comparison: licensed HEAD superproject 0a88d6c4156283adb7e9333321bae8c9824a443c,
Integer module 875463847808ac12696ea9f5d879b1c5b5d20918,
`include/boost/integer/common_factor.hpp` and `common_factor_rt.hpp`.
Compare unsigned magnitudes using boost::integer::gcd and lcm, only calling
lcm after a representability guard. No invocation of signed Boost gcd on
unrepresentable results, which would violate its documented precondition.
The external trace emits decimal gcd and lcm (or overflow) for every ordered
pair in [-48,48] followed by every ordered pair in the ordered edge set
[Int64.min, Int64.max, -1, 0, 1, 2, 3].

## Reference procedure and status

Use [Boost.Integer at the recorded module revision](https://github.com/boostorg/integer/tree/875463847808ac12696ea9f5d879b1c5b5d20918)
under the Boost Software License 1.0. Compile the external comparison program
with C++17 and `-O3 -DNDEBUG -ffp-contract=off`, using only the pinned Boost
headers. Compile the native trace with Mojo `-O3 -I src`. Both traces emit
9458 lines; match the complete streams. Mac arm64 passed with SHA-256
`d21fa7871c64a8db3f950191442804d51efd51b2c5db6fcae852d930797bc974`.
AMD verification is pending.

The native benchmark `benchmarks/integer_factors.mojo` uses one thread, two
warmups and seven timed samples, 65536 operations per sample, and preallocated
input pairs of sizes 64, 4096 and 65536. The wrapping UInt64 sequence has seed
20261223, multiplier 6364136223846793005 and increment 1442695040888963407.
Small magnitudes are the upper 32 bits modulo 65536; wide magnitudes are the
upper 63 bits. Negate the first input on odd indices and the second when the
index is not a multiple of three. Repeat the arrays to fill the sample.
Both drivers consume the sum of all results and measure operation time without
construction. The small panel compares stdlib, native and Boost gcd and lcm
(with the same checked multiplication in the Boost adapter). The wide panel
compares the two extended-range gcd implementations. Input storage is 16n
bytes plus container overhead and all kernels use constant scratch memory.

For the earlier Euclidean kernel on an Apple M2 Pro, Mojo 1.3.0 (421b1046) and Apple clang 21, all matching
checksums agreed across 105 native and 63 reference timing rows. The wide gcd
median at 65536 inputs was about 130 ns (129–134 ns range) versus Boost's 89 ns
(88–91 ns range); the small gcd was about 35 ns versus Boost's 22 ns and
stdlib's 22 ns. These are preliminary measurements under normal system load,
and the checked scalar implementation makes no speedup claim. Raw values and
host details are retained in the ignored profiling directory.
