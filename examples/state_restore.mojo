"""Resume the exact view that was open at pause time."""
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
    var draft = m.add_state(editor)
    var preview = m.add_state(editor)
    var paused = m.add_state()
    _ = m.connect(draft, 1, preview)
    _ = m.connect(session, 2, paused)
    _ = m.connect(paused, 3, session, history=StateHistory.deep)
    m.start(session)
    for event in [1, 2, 3]:
        _ = m.dispatch(event)
    print(m.is_active(preview))
    m.stop()
    m.start(session, history=StateHistory.shallow)
    print(m.is_active(draft))
