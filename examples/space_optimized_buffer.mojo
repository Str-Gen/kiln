"""Keep a recent history with a small allocation while idle."""

from datastructures import SpaceOptimizedBuffer


def main() raises:
    var history = SpaceOptimizedBuffer[Int](6, min_capacity=2)
    for i in range(10):
        var old = history.append(i)
        if old:
            print("expired", old.value())
    print(history[0], history[5], history.reserved_capacity())
    history.clear()
    print(history.capacity(), history.reserved_capacity())
