# Exact integer counts

[Source](../src/datastructures/exact_counting.mojo) · [BigInt arithmetic](big-integer.md)

These functions take machine integer indices. Each result owns its
BigInt storage, with no mutation of the arguments or persistent tables.
The keyword-only `max_bits` bounds the magnitude of a result. It
defaults to 1,048,576 bits (128 KiB of magnitude words). This is a
limit on the mathematical answer. Temporaries, list capacity and
metadata require additional memory. An explicit larger budget is
subject to host allocation limits. Zero needs zero bits and one
needs one. Check a negative budget first (`CountingError.invalid_budget`),
then argument domains, then `CountingError.output_limit` if the answer
does not fit. No partial result escapes on failure.

## E245 · Factorials and double factorials

[Example](../examples/big_factorial.mojo) · [Tests](../tests/test_big_factorial.mojo)

`big_factorial(n)` multiplies 1 through n. `double_factorial(n)`
multiplies the positive integers through n of the same parity as n.
Both require n ≥ 0, raising `negative_index` otherwise. The empty
product is one. Up to 20 a direct UInt64 product suffices. Tests compare it to
pinned `std.math.factorial` in the machine result range. They also
multiply directly and check prime valuations and parity identities.

### Balanced products

The product routine takes a positive first factor, count m and
compile-time stride one or two. The last factor must fit UInt64.
At most one factor can be one, so a nonempty product has at least
m bits. The upper half also contributes at least the number of
factors in that half times the floor of log₂ of its first member
to the floor of log₂ of the product. Compute this lower bound in
Int128 to handle even Int.max indices before traversing the range.

Split by count until the count times the largest factor's bit length
is at most 64. Every prefix then fits in UInt64. Combine disjoint
adjacent products with BigInt multiplication. All factors are positive,
so a subtree exceeding the bit cap proves the entire product too large.
A product of nonzero L- and R-bit integers has L+R−1 or L+R bits.
Check the lower bound before multiplying and the exact length afterward.

Let M(W) be the [cost to multiply](big-integer.md#costs) W-word
integers. For W result words the tree takes O(1+m+M(W) log W) time and
O(W+log(m+2)) space. At depth j there are at most 2ʲ products of
O(1+W/2ʲ) words, and the products of one level cost at most O(M(W))
together. For a nonempty product m ≤ 32W. Retaining one sibling
per level costs a geometric sum of word storage. The same worst-case
bounds apply with W for the uncapped result on rejection.

## E246 · Rising and falling factorials

[Example](../examples/shifted_factorial.mojo) · [Tests](../tests/test_shifted_factorial.mojo)

`rising_factorial(x, order)` returns the product of x+i for
0 ≤ i < order. `falling_factorial(x, order)` uses x−i instead.
Both accept an Int or a borrowed BigInt start, retain no references
and return an independent signed BigInt. The order must be a nonnegative
Int (`negative_order` otherwise). The empty product is one, including
at x = 0. Check the budget first. For positive order any range
containing zero returns zero even if `max_bits` is zero.

Compute the endpoints for machine inputs in Int128. After checking
for zero, every factor has the same sign and each magnitude fits
UInt64. Traverse the magnitudes in increasing order and negate the
result exactly for negative factors and odd order. A starting magnitude
of at least 2⁶³ cannot reach zero with a machine order. This case uses
a second implementation of the same product-tree policy, making one
arbitrary-precision factor per leaf. Check a lower bound from the
upper half before recursing. No signed endpoint addition is required.

For m factors and W result words, machine starts have the balanced
product bounds above. For a BigInt start with L words bounding every
factor, each level has at most 2ʲ nodes on O(⌈m/2ʲ⌉ L) words.
With T = mL this gives O(1+M(T) log T) time and O(1+T) space. Order zero is constant
work even for a large base. The tests compare the falling product
and the shifted rising product to pinned `std.math.perm` through 20
and check explicit signed products across both machine endpoints.

## E247 · Binomial coefficients

[Example](../examples/binomial_coefficient.mojo) · [Tests](../tests/test_binomial_coefficient.mojo)

`binomial_coefficient(n,k)` returns the number of k-element subsets
of an n-element set as an independent BigInt. Reject negative n
or k with `CountingError.negative_index`. As in pinned `std.math.comb`,
return zero if k > n and one if k = 0 or k = n. The default bit
cap applies. Compare to the pinned computation through row 66 on 64-bit
machines. For rows up to 62 compute the multiplicative recurrence
in UInt64. The largest transient numerator is at most 31 C(62,31),
which fits even before division.

Otherwise use symmetry to choose r = min(k,n−k). For r > 0,
each factor (n−j)/(r−j) for 0 ≤ j < r is at least n/r. Thus
r⌊log₂(⌊n/r⌋)⌋ is a lower bound on the binary exponent. Check it
against the budget in Int128 before iterating.

If n fits 32 bits and r times its bit length is below 2,048, use a
recurrence. Start at C(n,0) = 1. Multiply C(n,i) by n−i and divide by i+1.
Counting pairs of an (i+1)-set and one distinguished element gives
the same number as picking an i-set and then one new element.
Thus the division is exact at every step. Let w be the bit length of n.
Group up to ⌊32/w⌋ consecutive steps. Both products of factors
fit one word. Their ratio telescopes to the same exact coefficient
update. This saves full passes over the magnitude words, updated
in place, for O(1+rW) work and O(1+W) storage.

Otherwise factor the result. Write it as the product of the r integers
from n−r+1 through n over r!. Only primes up to r divide r!. Sieve
those primes and strip each one from its multiples among the r
integers. Legendre's formula gives the exponent that remains for it
in the quotient. The stripped integers and the remaining prime powers
multiply to the result, so nothing larger is ever formed. Pack them
into words and multiply neighbors level by level.

Stripping prime p takes at most ⌈r/pʲ⌉ divisions for each power
pʲ ≤ n. Summing gives O(r log log r + r log n / log r) word steps. The
products add O(M(W) log W) time. Storage is O(1+W) since r ≤ 32W.
Tests check Pascal rows, sums, symmetry and integer remainders, and
compare both methods directly around the cutoff.

## E248 · Indexed Fibonacci numbers

[Example](../examples/fibonacci.mojo) · [Tests](../tests/test_fibonacci.mojo)

`fibonacci(n)` returns F(n), starting with F(0) = 0 and F(1) = 1.
`fibonacci_pair(n)` returns two independent BigInt values (F(n),F(n+1)).
Each requires n ≥ 0 (`negative_index` otherwise). The bit budget
applies to each requested output. For example, n = 0 with a zero-bit
budget succeeds for the single value and fails for the pair.

For n ≥ 1, F(n+2) ≥ 2F(n), so F(n) needs at least ⌈n/2⌉ bits.
Check the bound first, using ⌊n/2⌋+1 for the pair without forming
n+1 as a machine index. Compute an initial prefix p ≤ 92 by simple
addition. Its neighbor F(p+1) fits UInt64. Maintain the invariant
(a,b) = (F(p),F(p+1)) as each remaining binary digit extends p.
The addition formula F(p+q) = F(p)F(q+1) + F(p−1)F(q) for p ≥ 1
follows by induction on q. In particular,

* F(2p) = a(2b−a)
* F(2p+1) = a²+b²
* F(2p+2) = F(2p)+F(2p+1)

Select the adjacent pair for the next prefix, transferring the new
integers into place. For a single large index, compute the pair for
⌊n/2⌋ and use just the required final formula. Check actual output
lengths before return.

There are O(log(n+2)) arithmetic steps. F(n) ≤ 2ⁿ by induction, so
the bounds on bits per step grow geometrically with the prefix index.
With W words in the larger requested answer this gives O(1+M(W))
total word operations and O(1+W) storage. The pinned
stdlib has no corresponding indexed Fibonacci operation. Tests use
sequential addition, binomial diagonals, Cassini's identity and pair
relations including the UInt64 boundary.
