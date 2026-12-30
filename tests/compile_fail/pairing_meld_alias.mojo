"""A queue cannot transfer its nodes to itself."""
from datastructures import AddressablePairingHeap


def earlier(a: Int, b: Int) -> Bool:
    return a < b


def main() raises:
    var heap = AddressablePairingHeap[Int, earlier]()
    _ = heap.push(4)
    heap.meld(heap)
