"""A transition cannot retain an event borrow in its action state."""
from std.collections import ImmSpan
from datastructures import StateMachine, StateActions, StateEntry


@fieldwise_init
struct Leak[o: ImmOrigin](StateActions):
    comptime Event = String
    var retained: ImmSpan[UInt8, Self.o]

    def signal(self, event: String) -> Int:
        return 0

    def enter_transition(mut self, entry: StateEntry, event: String) raises:
        self.retained = event.as_bytes()


def main() raises:
    var m = StateMachine(Leak(StringSpan("").as_bytes()))
    _ = m.add_state()
    _ = m.connect(0, 0, 0)
    m.start(0)
    _ = m.dispatch(String("owned"))
    print(len(m.actions.retained))
