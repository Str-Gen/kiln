"""Greatest common divisors by leading-word batches and recursive halves."""
from std.bit import count_leading_zeros
from ._big_words import _trim, _compare_words, _difference_words
from ._big_product import _product_words
from ._big_division import (
    _add_words,
    _divide_words,
    _join_words,
    _slice_words,
)

# Words in the smaller operand, and above the target within a recursion,
# where matrices of half the size beat steps on the leading words.
comptime _HALF_GCD_WORDS = 400
comptime _HALF_STEP_WORDS = 120


def _top(x: List[UInt32], n: Int, shift: Int) -> Int64:
    # Top 62 bits aligned to the larger magnitude. Missing high words are zero.
    var high = UInt64(0)
    if n == len(x):
        high = UInt64(x[n - 1]) << 32
    high |= UInt64(x[n - 2])
    if shift <= 0:
        return Int64(high >> UInt64(-shift))
    return Int64(
        (high << UInt64(shift)) | (UInt64(x[n - 3]) >> UInt64(32 - shift))
    )


def _batch(mut x: List[UInt32], mut y: List[UInt32]) -> Bool:
    # x >= y > 0. Both leading windows have the same unit.
    var n = len(x)
    if len(y) < n - 1:
        return False
    var shift = Int(count_leading_zeros(x[n - 1])) - 2
    var high = _top(x, n, shift)
    var low = _top(y, n, shift)
    var a = Int64(1)
    var b = Int64(0)
    var c = Int64(0)
    var d = Int64(1)
    while low >= (Int64(1) << 31):
        var q = high // low
        var rem = high - q * low
        var u = a - q * c
        var v = b - q * d
        # The omitted fractions of x and y lie in [0,1).
        # Bound both the remainder and the previous divisor for
        # every possible tail before accepting this Euclidean step.
        var radius = abs(u) + abs(v)
        if (
            radius > Int64(Int32.max)
            or rem < radius
            or rem + radius >= low - abs(c) - abs(d)
        ):
            break
        a, b, c, d = c, d, u, v
        high, low = low, rem
    if b == 0:
        return False
    # The matrix row norms fit Int32.max. Each product sum
    # plus a signed base-2^32 carry fits in Int64. Both results
    # fit their old storage since the sequence decreases.
    var left = Int64(0)
    var right = Int64(0)
    for i in range(len(x)):
        var xi = Int64(x[i])
        var yi = Int64(y[i]) if i < len(y) else Int64(0)
        left += a * xi + b * yi
        right += c * xi + d * yi
        x[i] = UInt32(left)
        if i < len(y):
            y[i] = UInt32(right)
        left >>= 32
        right >>= 32
    _trim(x)
    _trim(y)
    return True


def _small(x: List[UInt32]) -> UInt64:
    var word = UInt64(0)
    if x:
        word = UInt64(x[0])
        if len(x) == 2:
            word |= UInt64(x[1]) << 32
    return word


struct _Reduction(Movable):
    """Nonnegative matrix of determinant one with (x, y) = [a b; c d] (x', y').

    Its inverse [d -b; -c a] also has integer entries, so both pairs have
    the same greatest common divisor.
    """

    var a: List[UInt32]
    var b: List[UInt32]
    var c: List[UInt32]
    var d: List[UInt32]

    def __init__(out self):
        self.a = [UInt32(1)]
        self.b = []
        self.c = []
        self.d = [UInt32(1)]

    def is_identity(self) -> Bool:
        return not self.b and not self.c

    def then(mut self, var next: Self):
        """Multiply by the matrix of a later reduction."""
        if self.is_identity():
            self = next^
            return

        def entry(
            u: List[UInt32], v: List[UInt32], p: List[UInt32], q: List[UInt32]
        ) -> List[UInt32]:
            return _add_words(_product_words(u, p), _product_words(v, q))

        var a = entry(self.a, self.b, next.a, next.c)
        var b = entry(self.a, self.b, next.b, next.d)
        var c = entry(self.c, self.d, next.a, next.c)
        self.d = entry(self.c, self.d, next.b, next.d)
        self.a = a^
        self.b = b^
        self.c = c^


def _window(x: List[UInt32], start: Int) -> UInt64:
    # The 64 bits from bit start. Missing high words are zero.
    var word = start // 32
    var bits = UInt128(0)
    for i in range(word, min(word + 3, len(x))):
        bits |= UInt128(x[i]) << UInt128(32 * (i - word))
    return UInt64(bits >> UInt128(start % 32))


def _combine_columns(
    mut u: List[UInt32],
    mut v: List[UInt32],
    a: UInt64,
    b: UInt64,
    c: UInt64,
    d: UInt64,
):
    # (u, v) = (u a + v c, u b + v d) for factors below 2^31, so that two
    # products and a carry fit in UInt64.
    var count = max(len(u), len(v))
    u.resize(count, 0)
    v.resize(count, 0)
    var left = UInt64(0)
    var right = UInt64(0)
    for i in range(count):
        var p = UInt64(u[i])
        var q = UInt64(v[i])
        left += p * a + q * c
        right += p * b + q * d
        u[i] = UInt32(left)
        v[i] = UInt32(right)
        left >>= 32
        right >>= 32
    u.append(UInt32(left))
    v.append(UInt32(right))
    _trim(u)
    _trim(v)


def _reduce_leading(
    mut x: List[UInt32], mut y: List[UInt32], mut m: _Reduction, keep: Int
) -> Bool:
    # Batch steps on the leading 2s-1 <= 63 bits. If both windows stay at
    # least 2^s, the entries are below 2^(s-1). The omitted bits then change
    # each result by less than half, so it stays above 2^(p+s-1) >= B^keep.
    var n = max(len(x), len(y))
    var top = (x[n - 1] if len(x) == n else 0) | (
        y[n - 1] if len(y) == n else 0
    )
    var length = 32 * n - Int(count_leading_zeros(top))
    var s = min(32, length - 32 * keep)
    if s < 2:
        return False
    var start = length - 2 * s + 1
    var u = _window(x, start)
    var v = _window(y, start)
    var least = UInt64(1) << UInt64(s)
    if min(u, v) < least:
        return False
    var a = UInt64(1)
    var b = UInt64(0)
    var c = UInt64(0)
    var d = UInt64(1)
    while True:
        if u >= v:
            var q = (u - least) // v
            if not q:
                break
            u -= q * v
            b += q * a
            d += q * c
        else:
            var q = (v - least) // u
            if not q:
                break
            v -= q * u
            a += q * b
            c += q * d
    if not b and not c:
        return False
    # Each product is below 2^63 - 2^32 and each carry is at most 2^31.
    var left = Int64(0)
    var right = Int64(0)
    x.resize(n, 0)
    y.resize(n, 0)
    for i in range(n):
        var p = Int64(x[i])
        var q = Int64(y[i])
        left += Int64(d) * p - Int64(b) * q
        right += Int64(a) * q - Int64(c) * p
        x[i] = UInt32(left)
        y[i] = UInt32(right)
        left >>= 32
        right >>= 32
    _trim(x)
    _trim(y)
    _combine_columns(m.a, m.b, a, b, c, d)
    _combine_columns(m.c, m.d, a, b, c, d)
    return True


def _subtract_most(
    mut x: List[UInt32], y: List[UInt32], keep: Int
) -> List[UInt32]:
    # Subtract the largest multiple of y that leaves x >= B^keep.
    var least = List[UInt32](length=keep, fill=0)
    least.append(1)
    var q, r = _divide_words(_difference_words(x, least), y)
    if q:
        x = _add_words(r, least)
    return q^


def _reduce_once(
    mut x: List[UInt32], mut y: List[UInt32], mut m: _Reduction, keep: Int
) -> Bool:
    # One division of the larger value. False means that none is possible.
    if _compare_words(x, y) >= 0:
        var q = _subtract_most(x, y, keep)
        if not q:
            return False
        m.b = _add_words(m.b, _product_words(q, m.a))
        m.d = _add_words(m.d, _product_words(q, m.c))
    else:
        var q = _subtract_most(y, x, keep)
        if not q:
            return False
        m.a = _add_words(m.a, _product_words(q, m.b))
        m.c = _add_words(m.c, _product_words(q, m.d))
    return True


def _reduce_top[
    cutoff: Int
](
    mut x: List[UInt32], mut y: List[UInt32], split: Int, keep: Int
) -> _Reduction:
    # Reduce x and y by the matrix of their digits from split up, which must
    # number at most 2 keep - 1. Both leading results are at least B^keep
    # and the entries are below B^(keep-1). The low digits therefore leave
    # both results above B^(split+keep-1).
    if min(len(x), len(y)) <= split + keep:
        return _Reduction()
    var high = _slice_words(x, split, len(x))
    var low = _slice_words(y, split, len(y))
    var m = _half_gcd[cutoff](high, low, keep)
    if m.is_identity():
        return m^
    var x0 = _slice_words(x, 0, split)
    var y0 = _slice_words(y, 0, split)

    def result(
        top: List[UInt32],
        u: List[UInt32],
        p: List[UInt32],
        v: List[UInt32],
        q: List[UInt32],
    ) {imm split} -> List[UInt32]:
        var shifted = _join_words(Span(top)[:0], top, split)
        return _difference_words(
            _add_words(shifted, _product_words(u, p)), _product_words(v, q)
        )

    x = result(high, m.d, x0, m.b, y0)
    y = result(low, m.a, y0, m.c, x0)
    return m^


def _half_gcd[
    cutoff: Int
](mut x: List[UInt32], mut y: List[UInt32], keep: Int) -> _Reduction:
    """Reduce x and y until they differ by less than B^keep.

    Require at most 2 keep - 1 trimmed words in each. Both results stay at
    least B^keep if the inputs are, and other inputs do not change. See
    Moller, On Schonhage's algorithm and subquadratic integer gcd
    computation, 2008. Two calls on half the words and O(1) products give
    O(M(n) log n) time for n words, with O(log n) recursion depth.
    """
    var m = _Reduction()
    if min(len(x), len(y)) <= keep:
        return m^
    var excess = max(len(x), len(y)) - keep
    if excess >= cutoff:
        m = _reduce_top[cutoff](x, y, keep, excess // 2 + 1)
        # Now x and y are close, or one is short. Two divisions
        # leave both within a word of half the excess.
        for _ in range(2):
            if not _reduce_once(x, y, m, keep):
                return m^
        excess = max(len(x), len(y)) - keep
        m.then(_reduce_top[cutoff](x, y, keep + 1 - excess, excess))
    # After the recursion only about one word of excess is left.
    while _reduce_leading(x, y, m, keep) or _reduce_once(x, y, m, keep):
        pass
    return m^


def _gcd_words[
    cutoff: Int = _HALF_GCD_WORDS, step: Int = _HALF_STEP_WORDS
](a: List[UInt32], b: List[UInt32]) -> List[UInt32]:
    """Greatest common divisor of trimmed magnitudes, zero for two zeros.

    For m <= n words use O(1+n+mn) time below the cutoff on m. Above it use
    O(n/m M(m) log m), where M is the product time. The first division costs
    that much and leaves m words. Each half-gcd then removes a constant
    fraction of them, so the costs sum to O(M(m) log m). Storage is O(m+n).
    """
    comptime assert cutoff >= 8 and step >= 8, "too few words to halve"
    # Work on copies. After a successful batch, x >= y.
    var x = a.copy()
    var y = b.copy()
    if _compare_words(x, y) < 0:
        x, y = y^, x^
    while len(y) >= cutoff:
        # Without a reduction y has at most about 3/4 of the words, so the
        # division shortens x. Otherwise it leaves their small difference.
        var split = len(x) // 2
        _ = _reduce_top[step](x, y, split, (len(x) - split) // 2 + 1)
        if _compare_words(x, y) < 0:
            swap(x, y)
        var _, r = _divide_words(x, y)
        x = y^
        y = r^
    while y and len(x) > 2:
        if not _batch(x, y):
            var _, r = _divide_words(x, y)
            x = y^
            y = r^
    if not y:
        return x^
    var high = _small(x)
    var low = _small(y)
    while low:
        high, low = low, high % low
    var result: List[UInt32] = [UInt32(high), UInt32(high >> 32)]
    _trim(result)
    return result^
