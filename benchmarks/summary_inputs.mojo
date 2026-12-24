"""Deterministic finite streams for paired, weighted and independent summaries."""


def reading(i: Int, j: Int, mode: Int) -> Float64:
    var t = i + 13 * j + 7
    if mode == 0:
        return (
            Float64((4231 * t + 97 * (t * t % 1009) + 311 * j) % 2047 - 1023)
            / 64
        )
    if mode == 1:
        return Float64(t * (j + 3) % 5 - 2)
    if mode == 2:
        return Float64(i) / 64 + Float64(j) / 8
    return Float64(j - 3)


def mass(i: Int, mode: Int) -> Float64:
    if mode == 1 and i % 11 == 7:
        return 0
    return Float64(1 + (37 * i + 7) % 29) / 8


def columns[width: Int](n: Int, mode: Int) -> List[SIMD[.float64, width]]:
    """Pack eight independent time series into contiguous groups of width."""
    var out = List[SIMD[.float64, width]](capacity=8 * n // width)
    for base in range(0, 8, width):
        for i in range(n):
            var row = SIMD[.float64, width](0)
            for j in range(width):
                row[j] = reading(i, base + j, mode)
            out.append(row)
    return out^
