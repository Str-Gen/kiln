from datastructures import StateActions, StateMachine


@fieldwise_init
struct Door(StateActions):
    comptime Event = Int

    def signal(self, event: Int) -> Int:
        return 0

    def allow(mut self, rule: Int, event: Int) raises -> Bool:
        return event == 17

    def unmatched(mut self, event: Int) raises:
        print("locked")


def main() raises:
    var machine = StateMachine(Door())
    var closed = machine.add_state()
    var opened = machine.add_state()
    _ = machine.connect(closed, 0, opened, guarded=True)
    machine.start(closed)
    _ = machine.dispatch(3)
    _ = machine.dispatch(17)
    print(machine.is_active(opened))
