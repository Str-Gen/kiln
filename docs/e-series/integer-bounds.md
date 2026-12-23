# Checked integer power bounds

E003 adds `checked_integer_log2(value)` and `power_of_two_bounds(value)` for
signed and unsigned integer scalars of 8–64 bits, including the target-sized
scalar types. The first returns the highest set-bit index as Int. The second
returns the greatest power of two at most the argument and the least power of
two at least the argument, both in the input type. Both reject nonpositive
arguments; the latter also rejects an unrepresentable upper power. Each
operation uses constant time and space in the fixed-word model, owns no
storage, and leaves inputs unchanged. Invalid scalar types fail compilation.

Use the pinned std.bit log2_floor primitive after checking positivity. The
highest set-bit index k satisfies 2^k <= x < 2^(k+1). Construct the lower
power with a checked-range shift, then return it twice if the input is itself
a power of two. Otherwise the upper power exists exactly when k is below the
largest representable power index of the input type. The check precedes the
shift. No shift by 64 and no signed overflow are required. The stdlib
log2_floor, log2_ceil and next_power_of_two overlap on positive representable
inputs; native tests compare them and independently double powers to enumerate
small fixtures. All ten integer dtype specializations, signed minima,
nonpositive inputs, exact powers and neighboring values are exercised.

Reference: [Boost.Integer integer_log2.hpp](https://github.com/boostorg/integer/blob/875463847808ac12696ea9f5d879b1c5b5d20918/include/boost/integer/integer_log2.hpp),
Boost Software License 1.0, [superproject and module pins](integer-factors.md).
Boost's log2 requires positive inputs. The external adapter computes the
corresponding unsigned bounds, explicitly reports overflow, and emits
(exponent, lower, upper or overflow) for 1–65536, then each neighbor and exact
power for exponents 1–63, then UInt64.max. Mac arm64 matched all 65726 records,
SHA-256 `c4c53b7c039e3ced45873d0eef3e57b6260cabf35521d6a6e96ae58e01be707f`.
Separate floating and 128-bit input compiles were rejected. AMD pending.

`benchmarks/integer_bounds.mojo` uses the E001 wrapping recurrence and sets
bit zero in each generated UInt64 to ensure positivity. Compare the checked
logarithm, std.bit log2_floor and Boost integer_log2 on matching inputs at
64, 4096 and 65536 entries. Repeat each array for 65536 operations per sample,
consume the sum of indices, exclude input construction, two warmups and seven
samples. Inputs occupy 8n bytes plus container overhead and per-call scratch
is constant. Native `-O3` and C++17 `-O3 -DNDEBUG -ffp-contract=off` on Apple M2
Pro, Mojo 1.3.0 and Apple clang 21 produced identical checksums. The native
checked medians were 2.52, 2.56 and 1.16 ns compared with Boost 1.73, 2.23 and
2.32 ns; stdlib 2.91, 1.39 and 1.39 ns. These short timings under system load
are preliminary. No speedup claim is made.
