from datastructures import StreamingDensity


def main() raises:
    var price = StreamingDensity[2](3, 2)
    for i in range(1, 5):
        price.update(
            SIMD[DType.float64, 2](Float64(i), Float64(5 - i)), Float64(i)
        )
    var edge, mass = price.bin(1)
    print(edge, mass, price.total_weight())
