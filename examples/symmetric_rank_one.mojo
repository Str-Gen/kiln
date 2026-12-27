from datastructures import SymmetricMatrix


def main() raises:
    var a = SymmetricMatrix[True](3)
    var v: List[Float64] = [1, -2, 3]
    a.rank_one_update[4](0.5, v)
    print(a.to_dense())
