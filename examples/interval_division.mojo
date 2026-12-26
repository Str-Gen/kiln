from datastructures import RealInterval


def main():
    var (left, right) = RealInterval(1, 2).split_divide(RealInterval(-2, 4))
    print(left.upper(), right.lower())
    var root = RealInterval(-1, 2).sqrt()
    print(root.lower(), root.upper())
