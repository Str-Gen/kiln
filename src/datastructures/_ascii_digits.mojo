"""Shared ASCII digit conversion for hex and integer text."""


@inline(.always)
def _digits[
    width: Int
](c: SIMD[DType.uint8, width]) -> SIMD[DType.uint8, width]:
    """Map ASCII 0-9 and either case of a-z to 0..35, all else to 255."""
    comptime V = SIMD[DType.uint8, width]
    var numeric = c - 48
    var letter = (c | 32) - 97
    return numeric.lt(10).select(
        numeric, letter.lt(26).select(letter + 10, V(255))
    )


@inline(.always)
def _symbols[
    width: Int, upper: Bool
](d: SIMD[DType.uint8, width]) -> SIMD[DType.uint8, width]:
    """Translate digit values 0..35 to ASCII."""
    comptime V = SIMD[DType.uint8, width]
    return d + d.lt(10).select(V(48), V(55 if upper else 87))
