from datastructures import airy_ai_many, airy_bi_prime


def main() raises:
    var x: List[Float64] = [-4, -1, 0, 1, 4]
    print(airy_ai_many[4](x))
    print(airy_bi_prime(0))
