from datastructures import IntervalSet, IntervalMap


def main() raises:
    var available = IntervalSet[Int]()
    available.add(9, 12)
    available.add(12, 17)  # Touching ranges join into [9,17).
    available.remove(13, 14)
    for item in available.ranges():
        print("Available:", item.low, item.high)

    var requested = IntervalSet[Int]()
    requested.add(11, 15)
    var bookable = available.intersection(requested)
    for item in bookable.ranges():
        print("Bookable:", item.low, item.high)

    # Default policy sums overlapping contributions and omits zero segments.
    var occupancy = IntervalMap[Int]()
    occupancy.add(9, 12, 1)
    occupancy.add(11, 15, 1)
    print("Occupancy at 11:", occupancy.get(11))  # 2
    occupancy.assign(13, 14, 0)  # Assignment of identity erases coverage.
    for item in occupancy.segments():
        print("Occupancy segment:", item.low, item.high, item.value)
