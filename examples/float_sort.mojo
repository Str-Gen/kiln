"""Sort waiting times and keep equal-priority records in arrival order."""
from std.math import nan
from datastructures import float_sort


@fieldwise_init
struct Reading(Movable):
    var delay: Float64
    var name: String


def main():
    var rows = List[Reading]()
    rows.append(Reading(nan[.float64](), "unknown"))
    rows.append(Reading(3.0, "later"))
    rows.append(Reading(-0.0, "first"))
    rows.append(Reading(0.0, "second"))
    float_sort[width=4](Span(rows), lambda r -> Float64: r.delay)
    for i in range(len(rows)):
        print(rows[i].name)
