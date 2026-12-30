"""Keep a working ticket if its replacement is invalid."""

from datastructures import ResourcePolicy, UniqueResource


@fieldwise_init
struct TicketPolicy(ResourcePolicy):
    comptime Resource = Int

    def valid(self, ticket: Int) -> Bool:
        return ticket >= 0

    def release(mut self, var ticket: Int):
        print("returned", ticket)


def main() raises:
    var owner = UniqueResource(TicketPolicy(), 7)
    var next = Optional(-1)
    if not owner.try_reset(next):
        print("keeping", owner.get(), "rejected", next.value())
    next = 9
    if owner.try_reset(next):
        print("using", owner.get())
