from datastructures import StateActions, StateMachine


@fieldwise_init
struct Light(StateActions):
    comptime Event = Int

    def signal(self, event: Int) -> Int:
        return event

    def enter(mut self, state: Int) raises:
        print("on" if state else "off")


def main() raises:
    var lamp = StateMachine(Light())
    var off = lamp.add_state()
    var on = lamp.add_state()
    _ = lamp.connect(off, 0, on)
    _ = lamp.connect(on, 0, off)
    lamp.start(off)
    _ = lamp.dispatch(0)
    _ = lamp.dispatch(0)
    lamp.stop()
