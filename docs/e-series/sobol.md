# Sobol digital net

Implement dimension-parametric Sobol point generator with fixed bit width
and a trait describing primitive polynomial and odd initial direction
numerators per dimension. Use independently derived primitive polynomial
recurrence over GF(2), dimension 1 standard powers of two. Support small
known direction set from independently authored parameters, expose custom
policy with compile-time dimension/width checks and runtime degree/numerator
checks; primitive polynomial property is a caller-supplied law. Store
directions and current point, skip initial all-zero point to match Boost.
Advance via XOR direction indexed by trailing zeros of new index, O(d)
step; seek from Gray code O(d*w), reject exhaustion with no change. Fixed
storage O(d*w) and no heap, owned point snapshots. Test known 1D/2D prefixes,
custom policy, boundary widths, seek/restart, independent direct Gray-code
model. Compare Boost default matching documented initial numerators; for
custom policy compare Boost custom table when matching. No copied upstream
large direction tables.

Default `SobolSmallDirections` covers dimensions 1–3, with polynomials
x+1 and x²+x+1 and initial odd numerators 1 and (1,3). A custom
`SobolDirectionPolicy` can extend dimension and choose valid primitive
polynomials and numerators. The native suite includes a four-dimensional
policy and a structurally invalid even numerator. A degree larger than
word width raises during construction. These small parameters and the
standard direction recurrence replace the need for an upstream table.
Coordinates are exact UInt64 words, normalized conceptually by 2^bits.
`seek(k)` reconstructs point k from its Gray code and positions the engine
so next_point returns k+1; zero resets, max_index exhausts. The returned
point is an independent Array. Construction worst-case O(d*w²) word
operations, O(d*w) stored words. Each step XORs one direction per dimension
and copies the point; O(d) time. Seek worst-case O(d*w) and constant
extra scratch beyond owned state. No pinned stdlib Sobol generator.

Reference: [Boost.Random sobol.hpp](https://github.com/boostorg/random/blob/edf1d832230b608ab633d9e0756469a309430b68/include/boost/random/sobol.hpp),
`detail/gray_coded_qrng.hpp`, pinned revision/license as recorded in [E017](lcg.md).
Compare (dimension,width) = (1,16), (2,32), (3,64), seek after indexes
0,17,1024,65500, emit each coordinate of next 32 points. Mac exact
768-record match SHA256 `f282e65308f044094840c8662e471b0569b562dadbcea27262272cb544380869`.
Independent direct Gray-code multiplication model, prefix, seek and
exhaustion tests, two rejected compile-time shapes and packaged consumer
passed.

`benchmarks/sobol.mojo` seeks after index17, consumes all coordinates for
32768 points per sample using wrapping sum, construction/seek excluded,
one thread, two warmups and seven samples. Engine storage d*w direction
words, d point words and index. Same M2 Pro compiler and flags as E017.
All 21 checksums matched; native row-major baseline median 7.84,2.59,5.92
ns per point, matched Boost 5.48,9.80,12.59 ns. Experimental column-contiguous
direction storage matched tests and trace, medians 9.52,2.81,5.98 ns; matched
Boost repeat 3.02,5.50,6.62 ns illustrates load variation. Retain original
row-major for these dimensions. Alternative source and raw panels retained.
AMD verification and cross-architecture performance remain pending.
