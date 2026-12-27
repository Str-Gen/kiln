"""Time hierarchical dispatch with guards, shallow history and deferral."""
from datastructures import StateActions, StateMachine
from value_timing import header, measure


@fieldwise_init
struct Actions(StateActions):
    comptime Event = Int
    var total: UInt64

    def signal(self, event: Int) -> Int:
        return event & 3

    def record(mut self, k: Int):
        self.total = self.total * 65599 + UInt64(k)

    def enter(mut self, state: Int) raises:
        self.record(100 + state)

    def leave(mut self, state: Int) raises:
        self.record(200 + state)

    def transition(mut self, rule: Int, event: Int) raises:
        self.record(300 + rule)
        self.record(event)

    def allow(mut self, rule: Int, event: Int) raises -> Bool:
        self.record(400 + rule)
        return (event & 16) != 0

    def unmatched(mut self, event: Int) raises:
        self.record(500)


def prepare() raises -> StateMachine[Actions]:
    var a = StateMachine(Actions(0))
    _ = a.add_state()
    _ = a.add_state(0)
    _ = a.add_state(0)
    _ = a.add_state()
    _ = a.connect(0, 0, 3)
    _ = a.connect(0, 1, 3)
    _ = a.connect(1, 0, 2, guarded=True)
    a.defer_event(1, 2)
    _ = a.connect(2, 0, 1)
    _ = a.connect(2, 2, 2)
    _ = a.connect(3, 1, 0, history=True)
    _ = a.connect(3, 2, 3)
    _ = a.connect(3, 3, 0)
    a.start(0)
    return a^


def _run(n: Int) raises:
    var input = List[Int](capacity=n)
    var s = UInt64(20261227)
    for _ in range(n):
        s = s * 6364136223846793005 + 1442695040888963407
        input.append(Int(s >> 33))

    def mix() raises {input} -> UInt64:
        var a = prepare()
        for v in input:
            _ = a.dispatch(v)
        a.stop()
        return a.actions.total

    def resume() raises {input} -> UInt64:
        var a = prepare()
        for v in input:
            _ = a.dispatch((v & ~3) | 1)
        a.stop()
        return a.actions.total

    for j in range(-2, 7):
        measure(0, n, 1, j, mix)
        measure(1, n, 1, j, resume)


def main() raises:
    header()
    for n in [7, 65, 257, 1027, 4099]:
        _run(n)
