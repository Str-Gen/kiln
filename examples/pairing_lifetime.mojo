"""A live handle may belong to another queue. Cleared handles expire."""
from datastructures import AddressablePairingHeap


def earlier(a: Int, b: Int) -> Bool:
    return a < b


def label(value: Int) -> String:
    return String("job ", value)


def main() raises:
    comptime Jobs = AddressablePairingHeap[Int, earlier]
    var inbox = Jobs()
    var ready = Jobs()
    var job = inbox.push(12)
    ready.meld(inbox)
    print(job.expired(), inbox.contains(job))
    print(ready.read(job, label))
    ready.clear()
    print(job.expired(), ready.contains(job))
