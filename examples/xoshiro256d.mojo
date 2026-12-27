from datastructures import Xoshiro256


def main():
    var stream = Xoshiro256[1](123)
    var inside = 0
    for _ in range(10000):
        var x = stream.next_double()
        var y = stream.next_double()
        if x * x + y * y < 1:
            inside += 1
    print(4.0 * Float64(inside) / 10000)
