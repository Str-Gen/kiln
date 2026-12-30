"""Inspect a saved direct child and the leaf that was active under it."""
from datastructures import StateActions, StateHistory, StateMachine


@fieldwise_init
struct Actions(StateActions):
    comptime Event = Int

    def signal(self, event: Int) -> Int:
        return event


def main() raises:
    var m = StateMachine(Actions())
    var session = m.add_state()
    var editor = m.add_state(session)
    _ = m.add_state(editor)
    var preview = m.add_state(editor)
    var paused = m.add_state()
    _ = m.connect(session, 1, paused)
    m.start(preview)
    _ = m.dispatch(1)
    print(m.remembered(session, StateHistory.shallow).value())
    print(m.remembered(session).value())
