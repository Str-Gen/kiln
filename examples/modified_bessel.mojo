from datastructures import cyl_bessel_i, cyl_bessel_k_many


def main() raises:
    var x: List[Float64] = [1, 8, 35, 800, 1024]
    print(cyl_bessel_k_many[4, scaled=True](0.25, x))
    print(cyl_bessel_i[scaled=True](0.25, 1024))
