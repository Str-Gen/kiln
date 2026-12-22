"""Track booked time while individual reservations are cancelled."""
from datastructures import IntervalCoverage


def main() raises:
    var hours = IntervalCoverage([9, 10, 12, 13, 16])
    hours.add(9, 12, 2)
    hours.add(10, 13)
    hours.add(13, 16)
    print("hours booked", hours.covered_length())
    hours.remove(9, 12)
    print("remaining morning bookings", hours.multiplicity(9, 12))
    hours.remove(9, 12)
    print("hours after cancellation", hours.covered_length())
