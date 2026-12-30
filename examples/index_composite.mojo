"""Several bookings can share one exact composite time slot."""
from datastructures import IndexedRecord, MultiIndex


@fieldwise_init
struct Booking(IndexedRecord, Movable):
    comptime Primary = Tuple[Int, Int]
    comptime Secondary = Tuple[String, Int, Int]

    var tenant: Int
    var number: Int
    var name: String
    var day: Int
    var hour: Int

    def primary_key(self) -> Self.Primary:
        return (self.tenant, self.number)

    def secondary_key(self) -> Self.Secondary:
        return (self.name.copy(), self.day, self.hour)


def main() raises:
    var bookings = MultiIndex[Booking]()
    _ = bookings.insert(Booking(3, 10, "Hall", 2, 15))
    _ = bookings.insert(Booking(3, 4, "Hall", 1, 15))
    _ = bookings.insert(Booking(8, 10, "Hall", 2, 15))
    var slot = (String("Hall"), Int(2), Int(15))
    for row in bookings.equal_range(slot):
        print(row.tenant, row.number)
    for row in bookings.ordered():
        print(row.day, row.hour, row.tenant)
