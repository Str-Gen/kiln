from datastructures import BoundedCounter


def main() raises:
    var tickets = BoundedCounter(10)
    var peer = tickets.copy()
    print(tickets.try_reserve(6).value())
    print(Bool(peer.try_reserve(5)))
    _ = peer.fetch_add_saturating(10)
    print(tickets.load())
