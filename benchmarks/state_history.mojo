"""Measure setup and steady single-region event delivery with nested entry."""
from value_timing import header, measure
from datastructures import StateActions, StateMachine, StateHistory, StateEntry


struct Actions(StateActions):
    comptime Event = Int
    var trace: UInt64

    def __init__(out self):
        self.trace = 0

    def signal(self, event: Int) -> Int:
        return event % 10

    def mark(mut self, code: Int):
        self.trace = self.trace * 65599 + UInt64(code)

    def enter(mut self, state: Int) raises:
        self.mark(100 + state)

    def leave(mut self, state: Int) raises:
        self.mark(200 + state)

    def enter_transition(mut self, entry: StateEntry, event: Int) raises:
        self.mark(100 + entry.state)
        self.mark(event)


def _machine() raises -> StateMachine[Actions]:
    var m = StateMachine(Actions())
    _ = m.add_state()
    _ = m.add_state(0)
    _ = m.add_state(1)
    _ = m.add_state(1)
    _ = m.add_state(0)
    _ = m.add_state()
    _ = m.connect(2, 0, 3)
    _ = m.connect(3, 0, 2)
    _ = m.connect(1, 1, 4)
    _ = m.connect(4, 1, 1)
    _ = m.connect(0, 2, 5)
    _ = m.connect(5, 3, 0)
    _ = m.connect(5, 4, 0, history=True)
    _ = m.connect(5, 5, 0, history=StateHistory.deep)
    m.start(0)
    return m^


def _construct() raises -> UInt64:
    var m = _machine()
    m.stop()
    return m.actions.trace


def _work(mode: Int, n: Int) raises:
    var commands = List[Int](capacity=n)
    var x = UInt64(20261230)
    for i in range(n - 2):
        x = x * 6364136223846793005 + 1442695040888963407
        var command = Int(x >> 33) % (6 if mode == 1 else 8)
        if mode == 3:
            command = 0 if i % 3 == 0 else (2 if i % 3 == 1 else 5)
        commands.append(command)
    commands.append(2)
    commands.append(3)
    var m = _machine()

    def deliver() raises {mut m, commands} -> UInt64:
        m.actions.trace = 0
        for i in range(len(commands)):
            var cmd = commands[i]
            if cmd < 6:
                _ = m.dispatch(10 * (i + 1) + cmd)
            elif m.state().value() == 5:
                m.clear_history(
                    0, StateHistory.shallow if cmd == 6 else StateHistory.deep
                )
        return m.actions.trace + UInt64(m.state().value())

    var reps = max(1, 16384 // n)
    for sample in range(-2, 7):
        measure(mode, n, 1, sample, deliver, repetitions=reps)
    m.stop()


def main() raises:
    header()
    for sample in range(-2, 7):
        measure(0, 1, 1, sample, _construct, repetitions=4096)
    for n in [8, 65, 257, 4099, 65539]:
        for mode in range(1, 4):
            _work(mode, n)
