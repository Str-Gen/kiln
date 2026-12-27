from datastructures import StateActions, StateMachine


@fieldwise_init
struct Printer(StateActions):
    comptime Event = Int

    def signal(self, event: Int) -> Int:
        return event

    def transition(mut self, rule: Int, event: Int) raises:
        print("ready" if event == 1 else "printed")


def main() raises:
    var p = StateMachine(Printer(), capacity=2)
    var offline = p.add_state()
    var online = p.add_state()
    p.defer_event(offline, 0)
    _ = p.connect(offline, 1, online)
    _ = p.connect(online, 0, online)
    p.start(offline)
    _ = p.dispatch(0)
    var report = p.dispatch(1)
    print(report.replayed)
