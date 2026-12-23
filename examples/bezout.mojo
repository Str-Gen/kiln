from datastructures import extended_gcd


def main():
    var certificate = extended_gcd(-35, 22)
    print(certificate.gcd, certificate.x, certificate.y)
