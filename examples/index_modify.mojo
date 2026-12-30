"""A rejected reschedule leaves the original delivery intact."""
from datastructures import IndexedRecord, MultiIndex


@fieldwise_init
struct Delivery(Copyable, IndexedRecord, Movable):
    comptime Primary = Int
    comptime Secondary = Tuple[String, Int]

    var number: Int
    var street: String
    var hour: Int

    def primary_key(self) -> Int:
        return self.number

    def secondary_key(self) -> Self.Secondary:
        return (self.street.copy(), self.hour)


def main() raises:
    var deliveries = MultiIndex[Delivery]()
    _ = deliveries.insert(Delivery(1, "Market", 9))
    _ = deliveries.insert(Delivery(2, "West", 14))

    def move_to_west(mut row: Delivery):
        row.street = "West"
        row.hour = 11
        row.number += 1

    print(deliveries.modify(1, move_to_west), deliveries[1].street)
    print(deliveries.modify(2, move_to_west), deliveries[3].hour)
