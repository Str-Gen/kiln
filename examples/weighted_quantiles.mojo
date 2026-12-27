from datastructures import WeightedPSquareQuantiles


def main() raises:
    var ps: List[Float64] = [0.1, 0.9]
    var q = WeightedPSquareQuantiles[2](ps)
    for i in range(99):
        q.update(SIMD[DType.float64, 2](Float64(i), Float64(100 - i)), 1.5)
    print(q.estimate(0), q.estimate(1))
