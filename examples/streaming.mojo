"""Stream ordered values with segment boundaries."""

from datastructures import (
    transform_reduce,
    dot_product,
    IntSum,
    segmented_inclusive_scan,
)


def main() raises:
    var values: List[Int] = [3, 5, 4, 8, -2, 6]
    var flags: List[UInt8] = [0, 0, 1, 0, 0, 1]
    print(segmented_inclusive_scan[IntSum](values, flags))

    var weights: List[Float64] = [1.5, 2, -1]
    var measurements: List[Float64] = [4, 3, 2]
    print(dot_product(weights, measurements))

    def difference(x: Float64, y: Float64) -> Float64:
        return abs(x - y)

    def larger(x: Float64, y: Float64) -> Float64:
        return max(x, y)

    print(
        transform_reduce(weights, measurements, Float64(0), difference, larger)
    )
