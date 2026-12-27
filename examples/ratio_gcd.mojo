from datastructures import StaticRatio


def main():
    var frame = StaticRatio[1, 24]()
    var sample = StaticRatio[1, 48000]()
    var tick = frame.gcd(sample)
    comptime Tick = type_of(tick)
    comptime assert Tick.numerator == 1 and Tick.denominator == 48000
    print("seconds per tick ", tick)
    print("ticks per frame ", frame / tick)
