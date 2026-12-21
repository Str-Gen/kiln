"""Match documents and reconcile sorted streams of event IDs."""

from datastructures import (
    set_union,
    set_intersection,
    set_difference,
    set_symmetric_difference,
)


@fieldwise_init
struct Event(Copyable, Movable):
    var id: Int
    var description: String


def by_id(a: Event, b: Event) -> Bool:
    return a.id < b.id


def main():
    var python = [1, 3, 5, 6, 12]
    var mojo = [3, 4, 6, 7]
    print("Both terms", set_intersection(python, mojo))

    var local = [Event(4, "queued"), Event(4, "retried"), Event(8, "ready")]
    var remote = [Event(4, "received"), Event(6, "pending")]
    for event in set_union(local, remote, by_id):
        print(event.id, event.description)
    for event in set_difference(local, remote, by_id):
        print("Send", event.description)
    for event in set_symmetric_difference(local, remote, by_id):
        print("Unpaired", event.description)
