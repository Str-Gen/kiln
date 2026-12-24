from datastructures import cyl_bessel_j_prime_many, cyl_bessel_k_prime


def main() raises:
    var x: List[Float64] = [1, 2, 4, 8, 16]
    print(cyl_bessel_j_prime_many[4](2, x))
    print(cyl_bessel_k_prime(0, 3))
