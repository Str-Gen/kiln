from datastructures import SymmetricMatrix


def main() raises:
    var data: List[Float64] = [4, -1, 2, 3, 0, 5]
    var a = SymmetricMatrix[True](3, data)
    var x: List[Float64] = [1, 2, 3]
    print(a.matvec[4](x))
