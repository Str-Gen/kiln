"""Deterministic dyadic series, unequal samples and threshold ties."""


def observations(n: Int, index: Int, right: Bool) -> List[Float64]:
    var x = List[Float64](capacity=n)
    var s = UInt64(index + 371 if right else index + 17)
    var gain = Float64(1 << (index % 4)) if right else Float64(1)
    for i in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        var v = Int((s >> 32) % 33) - 16
        if index % 3 == 1 and i % 3 == 1:
            v = 0
        if index % 3 == 2:
            v += 3 * (i % 9 - 4)
        if i == 0:
            v = -3 if right else -5
        elif i == 1:
            v = 7 if right else 0
        elif i == 2:
            v = -4 if right else 9
        x.append(Float64(v) * gain / 8)
    return x^


def parameters(i: Int) -> Tuple[Float64, Float64, Float64]:
    return Float64(1 + i % 17) / 4, Float64(2 + i % 7), Float64(i % 13 - 6) / 16
