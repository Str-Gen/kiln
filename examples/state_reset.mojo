"""Forget the exact view while retaining the last workspace."""
from datastructures import StateActions, StateHistory, StateMachine


@fieldwise_init
struct Actions(StateActions):
    comptime Event = Int

    def signal(self, event: Int) -> Int:
        return event


def main() raises:
    var m = StateMachine(Actions())
    var session = m.add_state()
    _ = m.add_state(session)
    var studio = m.add_state(session)
    var home = m.add_state(studio)
    var document = m.add_state(studio)
    m.start(document)
    m.stop()
    m.clear_history(session, StateHistory.deep)
    print(Bool(m.remembered(session)))
    m.start(session, history=StateHistory.shallow)
    print(m.is_active(home))
    m.stop()
    m.clear_history()
