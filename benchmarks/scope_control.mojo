"""Time matching cleanup decisions and a sequence of resource replacements."""

from datastructures import ResourcePolicy, UniqueResource, on_scope_exit
from value_timing import header, measure


@fieldwise_init
struct Ticket[o: MutOrigin](ResourcePolicy):
    comptime Resource = Int
    var total: Pointer[UInt64, Self.o]

    def valid(self, ticket: Int) -> Bool:
        return ticket >= 0

    def release(mut self, var ticket: Int):
        self.total[] = self.total[] * 65599 + UInt64(ticket)


def _work[mode: Int](n: Int) raises:
    var values = List[Int](capacity=n)
    var s = UInt64(20261230)
    for _ in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        values.append(Int(s >> 33))

    def visit() {values} -> UInt64:
        var total = UInt64(0)
        comptime if mode == 4:
            var owner = UniqueResource(Ticket(Pointer(to=total)), -1)
            for i in range(len(values)):
                var cmd = values[i] & 3
                var candidate = Optional[Int]()
                if cmd != 0:
                    candidate = -1 if cmd == 1 else i
                _ = owner.try_reset(candidate)
            owner.reset()
        else:
            for v in values:

                def run() {v, mut total}:
                    total = total * 65599 + UInt64(v)

                def enabled() {v} -> Bool:
                    return Bool(v & 2)

                comptime if mode == 0:
                    if v & 3 == 3:
                        run()
                elif mode == 1:
                    with on_scope_exit(run, active=False) as state:
                        if v & 3 == 3:
                            state.arm()
                elif mode == 2:
                    with on_scope_exit(
                        run, active=Bool(v & 1), condition=enabled
                    ):
                        pass
                else:
                    var g = on_scope_exit(run)
                    g.disarm()
                    if v & 3 == 3:
                        g.arm()
                    var moved = g^
                    with moved:
                        pass
        return total

    var reps = max(1, 32768 // n)
    for sample in range(-2, 7):
        measure(mode, n, 1, sample, visit, repetitions=reps)


def main() raises:
    header()
    for n in [7, 65, 257, 4099, 65539]:
        comptime for mode in range(5):
            _work[mode](n)
