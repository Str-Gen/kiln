"""Exact integer counts with result bit limits and word-sized product leaves."""

from std.bit import count_leading_zeros
from ._big_words import _divide_word, _multiply_add_word
from .big_integer import BigInt


comptime _DEFAULT_BITS = 1 << 20


enum CountingError(Equatable, ImplicitlyCopyable, Writable):
    """Invalid budget, index, order or result too large for the budget."""

    case invalid_budget
    case negative_index
    case negative_order
    case output_limit


def _budget(max_bits: Int) raises CountingError:
    if max_bits < 0:
        raise CountingError.invalid_budget


def _fits(bits: Int, max_bits: Int) raises CountingError:
    if bits > max_bits:
        raise CountingError.output_limit


def _word_result(x: UInt64, max_bits: Int) raises CountingError -> BigInt:
    _fits(64 - Int(count_leading_zeros(x)), max_bits)
    return BigInt.from_unsigned(x)


trait _Factors:
    # Each nonempty subrange consists of positive increasing integers.
    # A single element must always be accepted as a leaf.
    def is_leaf(self, offset: Int, count: Int) -> Bool:
        ...

    def leaf(
        self, offset: Int, count: Int, max_bits: Int
    ) raises CountingError -> BigInt:
        ...


@fieldwise_init
struct _WordFactors[step: Int](_Factors):
    var first: UInt64

    def is_leaf(self, offset: Int, count: Int) -> Bool:
        # Pack a whole subtree when even count copies of the largest
        # factor's bit width fit one word.
        var last = self.first + UInt64(offset + count - 1) * UInt64(Self.step)
        var width = 64 - Int(count_leading_zeros(last))
        return count <= 64 // width

    def leaf(
        self, offset: Int, count: Int, max_bits: Int
    ) raises CountingError -> BigInt:
        var product = UInt64(1)
        for i in range(offset, offset + count):
            product *= self.first + UInt64(i) * UInt64(Self.step)
        return _word_result(product, max_bits)


@fieldwise_init
struct _WideFactors(_Factors):
    var first: BigInt

    def is_leaf(self, offset: Int, count: Int) -> Bool:
        return count == 1

    def leaf(
        self, offset: Int, count: Int, max_bits: Int
    ) raises CountingError -> BigInt:
        var result = self.first + BigInt(offset)
        _fits(result.bit_length(), max_bits)
        return result^


def _tree[
    S: _Factors
](
    source: S, offset: Int, count: Int, max_bits: Int
) raises CountingError -> BigInt:
    if source.is_leaf(offset, count):
        return source.leaf(offset, count, max_bits)
    var middle = count // 2
    var a = _tree(source, offset, middle, max_bits)
    var b = _tree(source, offset + middle, count - middle, max_bits)
    # Product bit length is the sum of lengths or one less.
    _fits(a.bit_length() - 1, max_bits - b.bit_length())
    var result = a * b
    _fits(result.bit_length(), max_bits)
    return result^


def _progression[
    step: Int
](first: UInt64, count: Int, max_bits: Int) raises CountingError -> BigInt:
    comptime assert step in (1, 2), "factor stride must be 1 or 2"
    if not count:
        return _word_result(1, max_bits)
    # At most one factor can equal one. Charge a stronger lower
    # bound for the upper half before visiting any product leaves.
    _fits(count, max_bits)
    var mid = count // 2
    var high = first + UInt64(mid) * UInt64(step)
    var log_floor = 63 - Int(count_leading_zeros(high))
    if Int128(count - mid) * Int128(log_floor) >= Int128(max_bits):
        raise CountingError.output_limit
    return _tree(_WordFactors[step](first), 0, count, max_bits)


def big_factorial(
    n: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Return n! as an owned BigInt with 0! = 1.

    Reject a negative budget, negative n or a result above max_bits.
    For W result words use O(1+n+M(W) log W) time and O(W+log(n+2)) space,
    where M is the cost to multiply.
    """
    _budget(max_bits)
    if n < 0:
        raise CountingError.negative_index
    if n <= 20:
        var product = UInt64(1)
        for i in range(2, n + 1):
            product *= UInt64(i)
        return _word_result(product, max_bits)
    return _progression[1](1, n, max_bits)


def double_factorial(
    n: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Return n!! = n(n-2)... as an owned BigInt with 0!! = 1!! = 1.

    Reject a negative budget, negative n or a result above max_bits.
    For W result words use O(1+n+M(W) log W) time and O(W+log(n+2)) space,
    where M is the cost to multiply.
    """
    _budget(max_bits)
    if n < 0:
        raise CountingError.negative_index
    return _progression[2](UInt64(2 - n % 2), n // 2 + n % 2, max_bits)


def _order(order: Int, max_bits: Int) raises CountingError:
    _budget(max_bits)
    if order < 0:
        raise CountingError.negative_order


def _shifted[
    rising: Bool
](x: Int128, order: Int, max_bits: Int) raises CountingError -> BigInt:
    _order(order, max_bits)
    if not order:
        return _word_result(1, max_bits)
    # A machine start plus or minus k-1 fits Int128. All magnitudes
    # fit UInt64, even when crossing Int.min or Int.max.
    var lo = x if rising else x - Int128(order - 1)
    var hi = x + Int128(order - 1) if rising else x
    if lo <= 0 and hi >= 0:
        return BigInt()
    var first = UInt64(-hi if hi < 0 else lo)
    var result = _progression[1](first, order, max_bits)
    result._negative = hi < 0 and Bool(order % 2)
    return result^


def _shifted[
    rising: Bool
](x: BigInt, order: Int, max_bits: Int) raises CountingError -> BigInt:
    if x.bit_length() <= 63:
        var m = Int128(x._unsigned())
        return _shifted[rising](-m if x.sign() < 0 else m, order, max_bits)
    _order(order, max_bits)
    if not order:
        return _word_result(1, max_bits)
    # Here |x| >= 2^63. No valid order can reach zero.
    _fits(x.bit_length(), max_bits)
    var negative = x.sign() < 0
    var first = x.magnitude()
    if negative == rising:
        first = first - BigInt(order - 1)
    var mid = order // 2
    var bound = (first + BigInt(mid)).bit_length() - 1
    if Int128(order - mid) * Int128(bound) >= Int128(max_bits):
        raise CountingError.output_limit
    var result = _tree(_WideFactors(first^), 0, order, max_bits)
    result._negative = negative and Bool(order % 2)
    return result^


def rising_factorial(
    x: Int, order: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Multiply order consecutive integers starting at x, increasing by one.

    Require nonnegative budget and order. The empty product is one.
    Return an owned BigInt or raise output_limit. For W result words
    use O(1+order+M(W) log W) time, where M is the cost to multiply,
    and O(1+W+log(order+2)) space.
    """
    return _shifted[True](Int128(x), order, max_bits)


def rising_factorial(
    x: BigInt, order: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Borrow x for the same increasing product, including order zero.

    Same errors and ownership as the Int overload. With at most L words
    per factor and T = order L use O(1+M(T) log T) time and O(1+T) space.
    """
    return _shifted[True](x, order, max_bits)


def falling_factorial(
    x: Int, order: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Multiply order consecutive integers starting at x, decreasing by one.

    Require nonnegative budget and order. The empty product is one.
    Return an owned BigInt or raise output_limit. For W result words
    use O(1+order+M(W) log W) time, where M is the cost to multiply,
    and O(1+W+log(order+2)) space.
    """
    return _shifted[False](Int128(x), order, max_bits)


def falling_factorial(
    x: BigInt, order: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Borrow x for the same decreasing product, including order zero.

    Same errors and ownership as the Int overload. With at most L words
    per factor and T = order L use O(1+M(T) log T) time and O(1+T) space.
    """
    return _shifted[False](x, order, max_bits)


# Order times bits of n from which factoring beats the recurrence.
comptime _PRIME_BITS = 2048


def _choose_steps(n: Int, r: Int) -> BigInt:
    # C(n,i+1) = C(n,i) (n-i) / (i+1), exact at every step. Pack adjacent
    # steps. For n < 2^32 both partial products fit one word since each
    # factor uses at most width bits.
    var value = BigInt(1)
    var width = 64 - Int(count_leading_zeros(UInt64(n)))
    var block = 32 // width
    for start in range(0, r, block):
        var top = UInt32(1)
        var bottom = UInt32(1)
        for i in range(start, min(start + block, r)):
            top *= UInt32(n - i)
            bottom *= UInt32(i + 1)
        _multiply_add_word(value._words, top, 0)
        var rem = _divide_word(value._words, bottom)
        debug_assert(rem == 0, "non-exact binomial division")
    return value^


def _product_of_words(var words: List[UInt64]) -> BigInt:
    # Multiply neighbors level by level, so operands stay balanced.
    var values = List[BigInt](capacity=len(words))
    for word in words:
        values.append(BigInt.from_unsigned(word))
    while len(values) > 1:
        var products = List[BigInt](capacity=(len(values) + 1) // 2)
        for i in range(0, len(values) - 1, 2):
            products.append(values[i] * values[i + 1])
        if len(values) % 2:
            products.append(values.pop())
        values = products^
    return values.pop() if values else BigInt(1)


def _choose_primes(n: Int, r: Int) -> BigInt:
    # C(n,r) is the product of n-r+1 through n over r!. Strip every prime
    # p <= r from the numerator, since only those divide r!, then restore
    # the powers that the quotient keeps. No factor needs a division.
    var words = List[UInt64]()
    var word = UInt64(1)

    def push(factor: UInt64) {mut words, mut word}:
        if word > UInt64.max // factor:
            words.append(word)
            word = factor
        else:
            word *= factor

    var first = n - r + 1
    var rest = List[UInt64](capacity=r)
    for i in range(r):
        rest.append(UInt64(first + i))
    var composite = List[Bool](length=r + 1, fill=False)
    for p in range(2, r + 1):
        if composite[p]:
            continue
        if p <= r // p:
            for multiple in range(p * p, r + 1, p):
                composite[multiple] = True
        var prime = UInt64(p)
        for i in range((p - first % p) % p, r, p):
            var value = rest[i]
            while value % prime == 0:
                value //= prime
            rest[i] = value
        # Legendre's formula for the exponent of p in n!/(r!(n-r)!).
        var a = n // p
        var b = r // p
        var c = (n - r) // p
        while a:
            for _ in range(a - b - c):
                push(prime)
            a //= p
            b //= p
            c //= p
    for value in rest:
        push(value)
    words.append(word)
    return _product_of_words(words^)


def binomial_coefficient(
    n: Int, k: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Return an exact owned count of k-subsets of an n-set.

    Reject a negative budget, negative index or oversized result.
    Return zero for k>n and one for k=0. With r=min(k,n-k) and W
    result words, few factors use O(1+rW) time. Others use
    O(r log log r + r log n / log r) word steps to factor the result,
    then O(M(W) log W) for multiplication cost M. Space is O(1+W).
    """
    _budget(max_bits)
    if n < 0 or k < 0:
        raise CountingError.negative_index
    if k > n:
        return BigInt()
    var r = min(k, n - k)
    if not r:
        return _word_result(1, max_bits)
    if r == 1:
        return _word_result(UInt64(n), max_bits)
    # The largest transient numerator is bounded by 31*C(62,31),
    # which fits UInt64. Higher rows may require additional bits.
    if n <= 62:
        var word = UInt64(1)
        for i in range(r):
            word = (word * UInt64(n - i)) // UInt64(i + 1)
        return _word_result(word, max_bits)

    # C(n,r) >= (n/r)^r. Use a conservative integer logarithm so
    # a huge central index cannot exhaust a small caller budget.
    var bound = 63 - Int(count_leading_zeros(UInt64(n // r)))
    if Int128(r) * Int128(bound) >= Int128(max_bits):
        raise CountingError.output_limit
    var width = 64 - Int(count_leading_zeros(UInt64(n)))
    var value = _choose_steps(
        n, r
    ) if width <= 32 and r * width < _PRIME_BITS else _choose_primes(n, r)
    _fits(value.bit_length(), max_bits)
    return value^


def _fib_seed(n: Int) -> Tuple[UInt64, UInt64]:
    # n <= 92 so even F(n+1) fits in a word.
    var a = UInt64(0)
    var b = UInt64(1)
    for _ in range(n):
        var next = a + b
        a = b
        b = next
    return a, b


def _even_fib(a: BigInt, b: BigInt) -> BigInt:
    return a * (b + (b - a))


def _odd_fib(a: BigInt, b: BigInt) -> BigInt:
    return a * a + b * b


def _fib_pair(n: Int) -> Tuple[BigInt, BigInt]:
    var prefix = n
    var remaining = 0
    while prefix > 92:
        prefix >>= 1
        remaining += 1
    var u, v = _fib_seed(prefix)
    var a = BigInt.from_unsigned(u)
    var b = BigInt.from_unsigned(v)
    # (a,b) = (F(p), F(p+1)) for the prefix p consumed so far.
    for i in range(remaining - 1, -1, -1):
        var even = _even_fib(a, b)
        var odd = _odd_fib(a, b)
        if (n >> i) & 1:
            b = even + odd
            a = odd^
        else:
            a = even^
            b = odd^
    return a^, b^


def fibonacci(
    n: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> BigInt:
    """Return owned F(n) from F(0)=0 and F(1)=1.

    Reject negative budget or index, then oversized F(n) alone.
    Use O(log(n+2)) arithmetic steps, O(1+M(W)) word work for
    multiplication cost M and O(1+W) space for W result words.
    """
    _budget(max_bits)
    if n < 0:
        raise CountingError.negative_index
    # F(n+2) >= 2 F(n) for n >= 1.
    _fits(n // 2 + n % 2, max_bits)
    if n <= 92:
        return _word_result(_fib_seed(n)[0], max_bits)
    var a, b = _fib_pair(n // 2)
    var result = _odd_fib(a, b) if n % 2 else _even_fib(a, b)
    _fits(result.bit_length(), max_bits)
    return result^


def fibonacci_pair(
    n: Int, *, max_bits: Int = _DEFAULT_BITS
) raises CountingError -> Tuple[BigInt, BigInt]:
    """Return independent F(n) and F(n+1) in order, starting at (0,1).

    Reject negative budget or index, then either result above max_bits.
    Use O(log(n+2)) arithmetic steps, O(1+M(W)) word work for
    multiplication cost M and O(1+W) space for W words in the larger
    result.
    """
    _budget(max_bits)
    if n < 0:
        raise CountingError.negative_index
    _fits(n // 2 + 1, max_bits)
    var a, b = _fib_pair(n)
    _fits(b.bit_length(), max_bits)
    return a^, b^
