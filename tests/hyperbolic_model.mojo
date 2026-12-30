"""Exact series through order 40, independent of fixed-point reduction."""

from datastructures import BigInt


def series(k: Int) -> Tuple[BigInt, BigInt, BigInt, BigInt]:
    """Odd and even numerators, common denominator, strict tail bound.

    At 0 < k <= 32 the next terms form a decreasing series bounded
    by a geometric tail with ratio 1/41. The last full term bounds
    the sum of all higher terms.
    """
    var den = BigInt(1)
    var odd = BigInt()
    var even = BigInt(1)
    var power = BigInt(1)
    for j in range(1, 41):
        power = power * BigInt(k)
        var scale = BigInt(32 * j)
        odd = odd * scale
        even = even * scale
        den = den * scale
        if j % 2 == 1:
            odd = odd + power
        else:
            even = even + power
    return (odd^, even^, den^, power^)
