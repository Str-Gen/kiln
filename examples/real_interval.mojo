from datastructures import RealInterval


def main():
    var a = RealInterval(-1, 4)
    var b = RealInterval(3, 8)
    var shared = a.intersection(b)
    print(shared.lower(), shared.upper())
    print(a.hull(b).contains(2.5))
