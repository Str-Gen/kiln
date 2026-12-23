"""Sort events by signed priority, retaining arrival order for ties."""

from datastructures import integer_sort


@fieldwise_init
struct Event(Copyable, Movable):
    var priority: Int32
    var description: String


def main():
    var events: List[Event] = [
        Event(3, "archive"),
        Event(-2, "start"),
        Event(3, "notify"),
    ]
    integer_sort(events, lambda event -> Int32: event.priority)
    for event in events:
        print(event.priority, event.description)

    var codes: List[UInt32] = [8, 0, 7, 7]
    integer_sort(codes)
    print(codes)
