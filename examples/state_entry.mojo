"""Use the triggering event to initialize nested views."""
from datastructures import StateActions, StateEntry, StateMachine


@fieldwise_init
struct Open(Movable):
    var document: String


@fieldwise_init
struct Actions(StateActions):
    comptime Event = Open

    def signal(self, event: Open) -> Int:
        return 0

    def enter_transition(mut self, entry: StateEntry, event: Open) raises:
        print("level", entry.depth, "opens", event.document)


def main() raises:
    var m = StateMachine(Actions())
    var closed = m.add_state()
    var editor = m.add_state()
    _ = m.add_state(editor)
    _ = m.connect(closed, 0, editor)
    m.start(closed)
    _ = m.dispatch(Open("notes"))
    m.stop()
