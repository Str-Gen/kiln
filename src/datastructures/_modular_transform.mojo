"""Number-theoretic transform modulo p = 2^64 - 2^32 + 1."""

from std.collections import Span

# The multiplicative group has order 2^32 (2^32 - 1) and generator 7.
comptime _PRIME = UInt64(0xFFFFFFFF00000001)
comptime _FOLD = UInt64(0xFFFFFFFF)
comptime _MAX_TRANSFORM = 1 << 32


@inline(.always)
def _mod_add(a: UInt64, b: UInt64) -> UInt64:
    var gap = _PRIME - b
    return a - gap if a >= gap else a + b


@inline(.always)
def _mod_subtract(a: UInt64, b: UInt64) -> UInt64:
    return a - b if a >= b else a + (_PRIME - b)


@inline(.always)
def _mod_multiply(a: UInt64, b: UInt64) -> UInt64:
    # Write the product as low + 2^64 mid + 2^96 high with 32-bit mid, high.
    # Modulo p, 2^64 = 2^32 - 1 and 2^96 = -1.
    var product = UInt128(a) * UInt128(b)
    var low = UInt64(product)
    var top = UInt64(product >> 64)
    var high = top >> 32
    var difference = low - high
    if low < high:
        # Wrapping added 2^64. The result stays nonnegative since
        # the wrapped difference is at least 2^64 - 2^32 + 1.
        difference -= _FOLD
    var fold = (top & _FOLD) * _FOLD
    var result = difference + fold
    if result < fold:
        # The wrapped sum is below 2^64 - 2^32, so this cannot wrap.
        result += _FOLD
    return result - _PRIME if result >= _PRIME else result


def _mod_power(base: UInt64, var exponent: UInt64) -> UInt64:
    var result = UInt64(1)
    var factor = base
    while exponent:
        if exponent & 1:
            result = _mod_multiply(result, factor)
        factor = _mod_multiply(factor, factor)
        exponent >>= 1
    return result


def _twiddles(size: Int) -> List[UInt64]:
    # Entry h+j holds w^j for the root w of order 2h, for each power h < size.
    var table = List[UInt64](length=size, fill=1)
    var h = size // 2
    var root = _mod_power(7, (_PRIME - 1) // UInt64(size))
    for j in range(1, h):
        table[h + j] = _mod_multiply(table[h + j - 1], root)
    for i in range(h - 1, 0, -1):
        table[i] = table[2 * i]
    return table^


def _forward(mut a: List[UInt64], start: Int, size: Int, table: List[UInt64]):
    # Decimation in frequency: natural order in, bit-reversed order out.
    # Finish each half before the other to stay in cache.
    if size < 2:
        return
    var h = size // 2
    var values = Span(a)[start : start + size]
    var roots = Span(table)[h:size]
    for j in range(h):
        var u = values.unsafe_get(j)
        var v = values.unsafe_get(j + h)
        values.unsafe_get(j) = _mod_add(u, v)
        values.unsafe_get(j + h) = _mod_multiply(
            _mod_subtract(u, v), roots.unsafe_get(j)
        )
    _forward(a, start, h, table)
    _forward(a, start + h, h, table)


def _inverse(mut a: List[UInt64], start: Int, size: Int, table: List[UInt64]):
    # Decimation in time from bit-reversed order, without the 1/size factor.
    if size < 2:
        return
    var h = size // 2
    _inverse(a, start, h, table)
    _inverse(a, start + h, h, table)
    var values = Span(a)[start : start + size]
    var roots = Span(table)[h:size]
    var u0 = values[0]
    var v0 = values[h]
    values[0] = _mod_add(u0, v0)
    values[h] = _mod_subtract(u0, v0)
    for j in range(1, h):
        # w^(-j) = -w^(h-j) since w^h = -1.
        var u = values.unsafe_get(j)
        var v = _mod_multiply(values.unsafe_get(j + h), roots.unsafe_get(h - j))
        values.unsafe_get(j) = _mod_subtract(u, v)
        values.unsafe_get(j + h) = _mod_add(u, v)


def _forward_thirds(mut a: List[UInt64], root: UInt64):
    # One radix-3 layer of a transform whose root has order len(a) = 3h.
    var h = len(a) // 3
    var cube = _mod_power(root, UInt64(h))
    var w = UInt64(1)
    for j in range(h):
        var x = a[j]
        var y = a[j + h]
        var z = a[j + 2 * h]
        # With 1 + cube + cube^2 = 0, x + c^2 y + c z = x - y - c(y - z).
        var turn = _mod_multiply(_mod_subtract(y, z), cube)
        a[j] = _mod_add(_mod_add(x, y), z)
        a[j + h] = _mod_multiply(_mod_add(_mod_subtract(x, z), turn), w)
        a[j + 2 * h] = _mod_multiply(
            _mod_subtract(_mod_subtract(x, y), turn), _mod_multiply(w, w)
        )
        w = _mod_multiply(w, root)


def _inverse_thirds(mut a: List[UInt64], root: UInt64):
    var h = len(a) // 3
    var cube = _mod_power(root, UInt64(h))
    var back = _mod_power(root, _PRIME - 2)
    var w = UInt64(1)
    for j in range(h):
        var x = a[j]
        var y = _mod_multiply(a[j + h], w)
        var z = _mod_multiply(a[j + 2 * h], _mod_multiply(w, w))
        var turn = _mod_multiply(_mod_subtract(y, z), cube)
        a[j] = _mod_add(_mod_add(x, y), z)
        a[j + h] = _mod_subtract(_mod_subtract(x, y), turn)
        a[j + 2 * h] = _mod_add(_mod_subtract(x, z), turn)
        w = _mod_multiply(w, back)


def _transform_size(digits: Int) -> Int:
    # Smallest 2^k or 3 * 2^k at least digits, to halve the padding steps.
    var size = 1
    while size < digits:
        size *= 2
    return 3 * (size // 4) if 3 * (size // 4) >= digits else size


struct _ModularTransform(Movable):
    """Roots for one length N, a power of two or three times one.

    N divides p-1 up to _MAX_TRANSFORM. O(N log N) per transform on N
    canonical residues, O(N) table, O(log N) recursion depth.
    """

    var size: Int
    var _part: Int
    var _root: UInt64
    var _table: List[UInt64]

    def __init__(out self, length: Int):
        """Prepare for at least 1 <= length <= _MAX_TRANSFORM values."""
        self.size = _transform_size(length)
        self._part = self.size // 3 if self.size % 3 == 0 else self.size
        self._root = _mod_power(7, (_PRIME - 1) // UInt64(self.size))
        self._table = _twiddles(self._part)

    def forward(self, mut values: List[UInt64]):
        """Transform in place into a fixed permuted order."""
        if self._part != self.size:
            _forward_thirds(values, self._root)
        for start in range(0, self.size, self._part):
            _forward(values, start, self._part, self._table)

    def inverse(self, mut values: List[UInt64]):
        """Undo forward in place, including the division by N."""
        for start in range(0, self.size, self._part):
            _inverse(values, start, self._part, self._table)
        if self._part != self.size:
            _inverse_thirds(values, self._root)
        # N divides p-1, so -(p-1)/N * N = 1.
        var scale = _PRIME - (_PRIME - 1) // UInt64(self.size)
        for i in range(self.size):
            values[i] = _mod_multiply(values[i], scale)
