"""Change either direction through an original donor handle."""
from datastructures import AddressablePairingHeap


def earlier(a: Int, b: Int) -> Bool:
    return a < b


def main() raises:
    comptime Jobs = AddressablePairingHeap[Int, earlier]
    var inbox = Jobs()
    var ready = Jobs()
    var job = inbox.push(12)
    _ = ready.push(4)
    ready.meld(inbox)
    print(ready.update(job, 2), ready.peek())
    print(ready.update(job, 9), ready.peek())
