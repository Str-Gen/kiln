"""Fold the two halves of a widened product for integer indexing."""


@inline(.always)
def _fold_hash[width: Int](x: SIMD[.uint64, width]) -> SIMD[.uint64, width]:
    comptime U = SIMD[.uint64, width]
    comptime if width == 1:
        var p = x.cast[.uint128]() * 0x9E3779B97F4A7C15
        return (p >> 64).cast[.uint64]() ^ p.cast[.uint64]()
    else:
        # Use packed 32x32 -> 64 products. In base B = 2^32 each
        # partial sum fits: (B - 1)^2 + (B - 1) < B^2.
        var digit = U(0xFFFFFFFF)
        var a = x & digit
        var b = x >> 32
        var lo = a * U(0x7F4A7C15)
        var carry = b * U(0x7F4A7C15) + (lo >> 32)
        var middle = a * U(0x9E3779B9) + (carry & digit)
        var hi = b * U(0x9E3779B9) + (carry >> 32) + (middle >> 32)
        return hi ^ (lo & digit) ^ (middle << 32)
