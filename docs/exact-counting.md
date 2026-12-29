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
product is one. Kiln uses pinned `std.math.factorial` within its
machine result range, through 20 on a 64-bit target. Tests also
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

For W result words, cost is O(1+m+W²) time and O(W+log(m+2)) space.
At depth j there are at most 2ʲ products of O(1+m/2ʲ) words, since
each input fits two words. Summing schoolbook costs over the tree
gives O(1+m²). For a nonempty product m ≤ 32W. Retaining one sibling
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
This gives O(1+(mL)²) time and O(1+mL) space. Order zero is constant
work even for a large base. The tests compare the falling product
and the shifted rising product to pinned `std.math.perm` through 20
and check explicit signed products across both machine endpoints.
