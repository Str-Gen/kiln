"""Prepare the first fields once, then borrow different inputs."""
from std.memory import OwnedPointer
from datastructures import bind_front


def charge(
    name: String, rate: OwnedPointer[Int], units: Int, extra: Int
) -> String:
    return name + " " + String(rate[] * units + extra)


def main() raises:
    var price = bind_front(charge, (String("hourly"), OwnedPointer(20)))
    print(price(3, 5))
    print(price(4, 0))
