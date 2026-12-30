"""A handle follows a job into its new priority queue."""
from datastructures import AddressablePairingHeap


def earlier(a: Int, b: Int) -> Bool:
    return a < b


def main() raises:
    comptime Jobs = AddressablePairingHeap[Int, earlier]
    var inbox = Jobs()
    var ready = Jobs()
    var early = inbox.push(2)
    _ = ready.push(7)
    ready.meld(inbox)
    print(inbox.contains(early), ready.contains(early))
    print(ready.pop(), ready.contains(early))
    print(ready.peek())
