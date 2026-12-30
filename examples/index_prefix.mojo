"""Omit trailing fields when querying the secondary ordering."""
from datastructures import MultiIndex
from index_composite import Booking


def main() raises:
    var bookings = MultiIndex[Booking]()
    _ = bookings.insert(Booking(3, 10, "Hall", 2, 15))
    _ = bookings.insert(Booking(3, 4, "Hall", 1, 15))
    _ = bookings.insert(Booking(8, 10, "Hall", 2, 11))
    _ = bookings.insert(Booking(5, 1, "Studio", 2, 15))
    for row in bookings.prefix((String("Hall"), Int(2))):
        print(row.hour, row.tenant, row.number)
