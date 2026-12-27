from datastructures import Signal, Connection

comptime Bus = Signal[List[Int], Int, Int]


def push[
    delta: Int
](mut bus: Bus, mut outbox: List[Int], n: Int, c: Connection) raises -> Int:
    outbox.append(n + delta)
    return n + delta


def once(
    mut bus: Bus, mut outbox: List[Int], n: Int, c: Connection
) raises -> Int:
    c.disconnect()
    outbox.append(n)
    return n


def fail(
    mut bus: Bus, mut outbox: List[Int], n: Int, c: Connection
) raises -> Int:
    outbox.append(-1)
    raise Error("slot failure")
