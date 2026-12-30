from datastructures import checked_lcm, gcd_magnitude, modular_exponentiation


def main() raises:
    print(gcd_magnitude(Int64.min, 0))
    print(checked_lcm(-12, 18))
    print(modular_exponentiation(7, 560, 561))  # 1, as in CLRS 31.6
