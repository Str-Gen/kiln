"""Closed booking windows: touching endpoints count as conflicts."""
from datastructures import IntervalOverlapTree


def main() raises:
    var bookings = IntervalOverlapTree[Int]()
    var morning = bookings.insert(9, 11)
    var duplicate = bookings.insert(9, 11)
    _ = bookings.insert(14, 16)
    var conflict = bookings.find_any_overlap(11, 12)
    if conflict:
        print("conflicting booking", conflict.value().id)
    _ = bookings.remove(morning)
    print(
        "conflicts after one cancellation:", len(bookings.all_overlaps(11, 12))
    )
    _ = bookings.remove(duplicate)
    print(
        "conflicts after both cancellations:",
        len(bookings.all_overlaps(11, 12)),
    )
