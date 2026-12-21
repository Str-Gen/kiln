"""Look up a timestamp without constructing a probe event."""

from datastructures import lower_bound, upper_bound, equal_range


@fieldwise_init
struct Event(Movable):
    var timestamp: Int
    var description: String


def main():
    var events: List[Event] = [
        Event(3, "queued"),
        Event(7, "started"),
        Event(7, "acknowledged"),
        Event(10, "finished"),
    ]
    var (first, last) = equal_range(events, 7, key=lambda e: e.timestamp)
    for i in range(first, last):
        print(events[i].description)

    var values = [1, 2, 2, 3]
    print(lower_bound(values, 2), upper_bound(values, 2))
