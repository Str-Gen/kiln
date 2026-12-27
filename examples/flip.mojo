from datastructures import flip


def shift(var base: Int, var offset: Int) -> Int:
    return base - offset


def main():
    var adjust = flip(shift)
    print(adjust(7, 40))
