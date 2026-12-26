"""Common degree schedule and dyadic grid with endpoints and nearby points."""

from std.math import ldexp


def degree(index: Int) -> Int:
    comptime degrees = [0, 1, 7, 16, 31, 64, 127, 192]
    comptime for j in range(8):
        if index == j:
            comptime value = degrees[j]
            return value
    return 0


def coordinate(i: Int, index: Int) -> Float64:
    var j = (421 * i + 13 + index * 73) % 1027
    if j <= 2:
        return Float64(j - 1)
    if j <= 42:
        var t = ldexp(Float64(1), -Int32(34 + (j - 3) // 2))
        return 1 - t if j % 2 else t - 1
    return Float64(2 * j - 1069) / 1024
