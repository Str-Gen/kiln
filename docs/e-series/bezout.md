# E002 signed Bézout certificates

`extended_gcd(a: Int64, b: Int64) -> BezoutCertificate` returns the unsigned gcd
and signed 128-bit coefficients x and y such that ax+by=gcd, including both
zeros (choose x=1,y=0). Apply Euclid's quotient recurrence to positive
magnitudes from E001, tracking two coefficient pairs. Reverse signs according
to the original inputs at the end. The invariant is that each remainder is
an integer combination of the initial magnitudes. Each division reduces the
nonzero remainder, the last nonzero remainder equals their gcd. Intermediate
coefficient magnitudes are bounded by the other input magnitude divided by
the gcd, including the terminating zero remainder. Signed 128-bit coefficients
and arithmetic leave ample room for signed-64-bit inputs. O(log(max(|a|,|b|)+1))
word operations and O(1) space, no allocation, mutation, borrowing or failure.

Test all signed pairs in [-48,48] against a divisor-enumeration model and verify
the certificate in signed 128-bit arithmetic. Check Int64.min/max, zeros,
consecutive Fibonacci numbers and signs. Boost extended_euclidean only accepts
strictly positive signed inputs. Compare gcd and certificate validity on those
inputs, with exact coefficients where starting order and recurrence coincide.

Reference: [Boost.Integer extended_euclidean.hpp](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/extended_euclidean.hpp),
Boost Software License 1.0, superproject and module pins as in
[integer factors](integer-factors.md). The pinned std.math gcd has no coefficient
output. Use CLRS fourth edition §31.2 for the extended Euclidean recurrence.

The external trace emits (gcd,x,y) for every ordered pair in [1,96]^2 with
Boost's signed-64-bit specialization and the native signed-128 coefficient
representation. On Apple arm64 the 9216 lines matched exactly, SHA-256
`27a0f592ac91a6d7919c71bec0726bede3b174894683adb485e80ea16027bddd`.
The native tests independently enumerate divisors on signed small pairs and
check the defining identity on those pairs, signed extrema and Fibonacci
inputs. AMD verification is pending.

`benchmarks/bezout.mojo` and an external Boost driver use the E001 seed and
wrapping recurrence, with each input equal to the upper 32 bits modulo 65535
plus one. Preallocate input arrays at sizes 64, 4096 and 65536, repeat the
arrays for 65536 operations per sample, consume the sum of all three certificate
fields, exclude construction, and collect seven samples after two warmups.
Use one thread, native `-O3` and C++17 `-O3 -DNDEBUG -ffp-contract=off`.
Input storage is 16n bytes plus container overhead and per-call scratch is
constant. Apple M2 Pro, Mojo 1.3.0 and Apple clang 21 produced identical
checksums. At n=65536 native median 37 ns (34–40 ns range) and Boost 34 ns
(32–38 ns range). The different coefficient widths reflect the wider native
contract. Measurements are preliminary under normal load.
