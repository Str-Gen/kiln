"""Bound the fraction remaining after an uncertain decay time."""
from datastructures import RealInterval, interval_exp


def main():
    var elapsed = RealInterval(3, 5)
    var rate = RealInterval(0.25)
    var remaining = interval_exp(-(rate * elapsed))
    print(remaining.lower(), remaining.upper())
    debug_assert(0.28 < remaining.lower() and remaining.upper() < 0.48)
