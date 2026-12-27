from datastructures import StaticRatio


def main():
    comptime Half = StaticRatio[-6, -12]
    comptime assert Half.numerator == 1
    comptime assert Half.denominator == 2
    print(Half())
