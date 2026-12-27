from datastructures import StaticRatio


def main():
    comptime a = StaticRatio[Int.max - 1, Int.max]()
    comptime b = StaticRatio[Int.max - 2, Int.max - 1]()
    comptime assert b < a
    print(b, " < ", a)
