from datastructures import TriangularMatrix


def main() raises:
    var a = TriangularMatrix[False, True](2)
    a.set(1, 0, 2)
    var b: List[Float64] = [1, 2, 3, 5]
    print(a.solve_many[2](b, 2))
