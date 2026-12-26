from datastructures import cyl_bessel_j_many, cyl_neumann


def main() raises:
    var x: List[Float64] = [0, 1, 2, 4, 8]
    print(cyl_bessel_j_many[4](1.5, x))
    print(cyl_neumann(1.5, 2))
