"""Find a log likelihood when the measured probability may be zero."""

from datastructures import RealInterval, interval_log
from std.math import inf


def main():
    var probability = RealInterval(0, 0.25)
    var score = interval_log(probability)
    print(score.lower(), score.upper())
    debug_assert(score.lower() == -inf[.float64]() and score.upper() < -1.38)
