from datastructures import partial


def below(limit: Int, var x: Int) -> Bool:
    return x < limit


def main():
    var small = partial(below, 10)
    print(small(9), small(10))
