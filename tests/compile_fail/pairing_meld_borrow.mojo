"""A saved value borrow cannot cross a node transfer."""
from datastructures import AddressablePairingHeap


def earlier(a: Int, b: Int) -> Bool:
    return a < b


def main() raises:
    var heap = AddressablePairingHeap[Int, earlier]()
    _ = heap.push(4)
    ref item = heap.peek()
    var other = AddressablePairingHeap[Int, earlier]()
    other.meld(heap)
    print(item)
