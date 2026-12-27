from datastructures import Xoshiro256


def main():
    var streams = Xoshiro256[4](SIMD[.uint64, 4](1, 2, 3, 4))
    print(streams.next_pp())
    print(streams.next_pp())
