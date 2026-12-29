"""Internal exact sums of finite binary64 values and products."""

from std.bit import count_leading_zeros
from std.collections import Array
from std.memory import bitcast
from std.math import inf


comptime _Signed = SIMD[DType.int128, 1]
comptime _Unsigned = SIMD[DType.uint128, 1]
comptime _Bins = Array[_Signed, 72]
comptime _MASK = (1 << 60) - 1


struct _Factor(ImplicitlyCopyable):
    # sign * mantissa * 2**(shift-1074), including subnormals and zeros.
    var sign: Int
    var mantissa: UInt64
    var shift: Int

    def __init__(out self, x: Float64):
        # The caller validates finiteness before decomposition.
        var bits = bitcast[.uint64](x)
        var exponent = Int((bits >> 52) & 2047)
        self.sign = -1 if bits >> 63 else 1
        self.mantissa = bits & UInt64(0x000FFFFFFFFFFFFF)
        if exponent:
            self.mantissa |= UInt64(1) << 52
        self.shift = max(0, exponent - 1)


def _add_product(mut bins: _Bins, a: _Factor, b: _Factor, orientation: Int):
    # A 106-bit product with up to 59 offset bits spans three bins.
    # Split the high digit from the unshifted product so no bits are lost.
    var sign = _Signed(a.sign * b.sign * orientation)
    var product = _Unsigned(a.mantissa) * _Unsigned(b.mantissa)
    var shift = a.shift + b.shift
    var index = shift // 60
    var offset = shift % 60
    var block = product << _Unsigned(offset)
    bins[index] += sign * _Signed(block & _Unsigned(_MASK))
    bins[index + 1] += sign * _Signed((block >> 60) & _Unsigned(_MASK))
    bins[index + 2] += sign * _Signed(product >> _Unsigned(120 - offset))


def _carry[n: Int](mut bins: Array[_Signed, n]):
    for i in range(n - 1):
        bins[i + 1] += bins[i] >> 60
        bins[i] &= _Signed(_MASK)


def _magnitude[n: Int](mut bins: Array[_Signed, n]) -> Tuple[Bool, Int]:
    # Carry the signed base-2^60 digits, returning sign and top index.
    _carry(bins)
    var negative = bins[n - 1] < 0
    if negative:
        for i in range(n):
            bins[i] = -bins[i]
        _carry(bins)
    var top = n - 1
    while top > 0 and not bins[top]:
        top -= 1
    return negative, top


def _scaled_products(mut bins: _Bins) -> Tuple[Float64, Int]:
    # Keep the leading two digits for a later division. Leave the
    # exponent separate since the unscaled sum can exceed Float64.
    var (negative, top) = _magnitude(bins)
    var head = Float64(UInt64(bins[top]))
    if top:
        head += Float64(UInt64(bins[top - 1])) / Float64(1 << 60)
    if negative:
        head = -head
    return head, 60 * top - 2148


def _round_products[halve: Bool = False](mut bins: _Bins) -> Float64:
    # Units of 2**-2148, or 2**-2149 for half the sum. Overflow returns
    # infinity so that each caller can report its own arithmetic error.
    return _round_bins[1074 + Int(halve)](bins)


def _round_bins[cut: Int, n: Int](mut bins: Array[_Signed, n]) -> Float64:
    # Signed base-2^60 digits with unit 2^(-1074-cut). A guard
    # digit above the largest possible rounding window is required.
    comptime assert cut >= 0 and n >= (cut + 2045) // 60 + 2
    var (negative, top) = _magnitude(bins)
    if not bins[top]:
        return 0
    var last = 60 * top + 63 - Int(count_leading_zeros(UInt64(bins[top])))
    if last > cut + 2097:
        return -inf[.float64]() if negative else inf[.float64]()
    var shift = max(cut, last - 52)
    var start = shift // 60
    var block = _Unsigned(bins[start]) | (_Unsigned(bins[start + 1]) << 60)
    var q = UInt64(block >> _Unsigned(shift % 60))
    if shift:
        var word = (shift - 1) // 60
        var halfway = UInt64(1) << UInt64((shift - 1) % 60)
        if UInt64(bins[word]) & halfway:
            var sticky = UInt64(bins[word]) & (halfway - 1)
            for i in range(word):
                sticky |= UInt64(bins[i])
            if sticky or (q & 1):
                q += 1
    var magnitude = q + (UInt64(shift - cut) << 52)
    if magnitude >= UInt64(0x7FF0000000000000):
        return -inf[.float64]() if negative else inf[.float64]()
    return bitcast[.float64](magnitude | (UInt64(negative) << 63))
