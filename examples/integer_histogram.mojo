"""Count offsets −2 through +2, recording both tails."""
from datastructures import IntegerAxis, IntegerHistogram


def main() raises:
    var axis = IntegerAxis(-2, 3)
    var offsets = IntegerHistogram(-2, 3)
    for x in [-3, -2, 0, 0, 2, 3, 7]:
        offsets.fill(x)
    print("zero", offsets[axis.index(0)])
    print("outside", offsets.underflow(), offsets.overflow())
