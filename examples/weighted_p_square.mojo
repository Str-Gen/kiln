from datastructures import WeightedPSquareQuantiles


def main() raises:
    var median = WeightedPSquareQuantiles(0.5)
    for i in range(32):
        median.update(Float64(i), Float64(1 + i % 3))
    print(median.total_weight(), median.estimate())
