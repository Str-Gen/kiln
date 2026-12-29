"""Price a path lazily from edge distances."""
from datastructures import (
    EdgePropertyMap,
    PropertyTransform,
    transform_properties,
)


@fieldwise_init
struct Charge(Movable, PropertyTransform):
    comptime Input = Int
    comptime Output = Int
    var per_km: Int

    def apply(self, km: Int) raises -> Int:
        return km * self.per_km


def main() raises:
    var km = EdgePropertyMap[Int]([2, 0, 1], [3, 7, 5])
    var fare = transform_properties(km, Charge(4))
    print(fare.get(0).value(), fare.get(2).value())
