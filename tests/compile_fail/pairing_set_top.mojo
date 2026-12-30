"""Top priority must not be writable through the shared borrow."""
from datastructures import AddressablePairingHeap


def earlier(a: Int, b: Int) -> Bool:
    return a < b


def main() raises:
    var heap = AddressablePairingHeap[Int, earlier]()
    _ = heap.push(4)
    ref item = heap.peek()
    item = 1
    print(heap.peek())
