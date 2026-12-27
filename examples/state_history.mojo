from datastructures import StateActions, StateMachine


@fieldwise_init
struct Player(StateActions):
    comptime Event = Int

    def signal(self, event: Int) -> Int:
        return event


def main() raises:
    var machine = StateMachine(Player())
    var running = machine.add_state()
    var loading = machine.add_state(running)
    var playing = machine.add_state(running)
    var paused = machine.add_state()
    _ = machine.connect(loading, 0, playing)
    _ = machine.connect(running, 1, paused)
    _ = machine.connect(paused, 2, running, history=True)
    machine.start(running)
    for code in [0, 1, 2]:
        _ = machine.dispatch(code)
    print(machine.is_active(playing))
