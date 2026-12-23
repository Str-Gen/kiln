from datastructures import FixedVectorView, cross_product


def main() raises:
    var a: Array[Int64, 3] = [1, 0, 0]
    var b: Array[Int64, 3] = [0, 1, 0]
    var result = cross_product(FixedVectorView(a), FixedVectorView(b))
    print(result[0], result[1], result[2])
