"""Report event types in order of first arrival."""

from datastructures import GrowingHistogram, GrowingCategoryAxis


def main() raises:
    comptime Tags = GrowingCategoryAxis[String]
    var events = GrowingHistogram[Tags](Tags(), 100)
    for name in ["saved", "loaded", "saved", "uploaded", "loaded"]:
        _ = events.fill(String(name))
    var names = events.axis()
    for i in range(len(events)):
        print(names.label(i), events.at(i))
