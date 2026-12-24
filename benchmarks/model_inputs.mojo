"""Deterministic regression, rank and signal samples for E065–E068."""

from inference_inputs import observations


def response(n: Int, index: Int, mode: Int, x: List[Float64]) -> List[Float64]:
    var y = observations(n, index, True)
    for i in range(n):
        if mode == 0:
            y[i] = 1.25 + 0.5 * x[i] + y[i] / 16
        elif mode == 1:
            y[i] = 2 * x[i] - 7
        elif mode == 2:
            y[i] = 3.25
        elif mode == 4:
            y[i] = x[i] + y[i] / 16
    return y^


def ordered_pairs(n: Int, index: Int) -> Tuple[List[Float64], List[Float64]]:
    var x = List[Float64](capacity=n)
    var y = List[Float64](capacity=n)
    var s = UInt64(index + 17)
    for i in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        x.append(Float64(i // (index % 2 + 1)))
        # Break every bucket tie with the original position.
        var bucket = Int((s >> 32) % 8191)
        if index % 4 == 0:
            bucket = i
        elif index % 4 == 1:
            bucket = n - 1 - i
        y.append(Float64(bucket * n + i + 1))
    return x^, y^


def neighborhood(n: Int, mode: Int) -> Int:
    if mode == 1:
        return 1
    if mode == 2:
        return min(n, 16)
    if mode == 3:
        return min(n, 17)
    if mode == 4:
        return min((n + 1) // 2, 257)
    return min(n, 1024)
