from datastructures import ResourcePolicy, UniqueResource


@fieldwise_init
struct TicketPolicy(ResourcePolicy):
    comptime Resource = Int

    def valid(self, ticket: Int) -> Bool:
        return ticket >= 0

    def release(mut self, var ticket: Int):
        print("return", ticket)


def main() raises:
    var owner = UniqueResource(TicketPolicy(), 42)
    owner.reset(17)
    print(owner.get())
    var ticket = owner.release()
    print("kept", ticket.value())
