"""Time context actions, exceptional exit and resource replacement."""
from std.memory import Pointer
from datastructures import (
    on_scope_exit,
    on_scope_success,
    on_scope_fail,
    UniqueResource,
    ResourcePolicy,
)
from value_timing import header, measure


enum Failed(ImplicitlyCopyable):
    case cancel


@fieldwise_init
struct Ticket[o: MutOrigin](ResourcePolicy):
    comptime Resource = Int
    var total: Pointer[UInt64, Self.o]

    def valid(self, ticket: Int) -> Bool:
        return ticket >= 0

    def release(mut self, var ticket: Int):
        self.total[] += UInt64(ticket)


def _run(n: Int) raises:
    var input = List[Int](capacity=n)
    var s = UInt64(20261227)
    for _ in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        input.append(Int(s >> 33))

    def cleanup() raises {input} -> UInt64:
        var total = UInt64(0)
        for v in input:

            def add() {v, mut total}:
                total += UInt64(v)

            with on_scope_exit(add) as control:
                if v & 1:
                    control.disarm()
        return total

    def success() raises {input} -> UInt64:
        var total = UInt64(0)
        for v in input:

            def add() {v, mut total}:
                total += UInt64(v)

            with on_scope_success(add) as control:
                if v & 1:
                    control.disarm()
        return total

    def cancel() raises {input} -> UInt64:
        var total = UInt64(0)
        for v in input:

            def add() {v, mut total}:
                total += UInt64(v)

            try:
                with on_scope_fail(add):
                    if v & 15 == 0:
                        raise Failed.cancel
            except:
                pass
        return total

    def resources() raises {input} -> UInt64:
        var total = UInt64(0)
        var item = UniqueResource(Ticket(Pointer(to=total)), -1)
        for v in input:
            if v & 7 == 0:
                _ = item.release()
            item.reset(v)
        item.reset()
        return total

    for j in range(-2, 7):
        measure(0, n, 1, j, cleanup)
        measure(1, n, 1, j, success)
        measure(2, n, 1, j, cancel)
        measure(3, n, 1, j, resources)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        _run(n)
