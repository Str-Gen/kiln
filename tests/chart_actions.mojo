"""Observable decisions with failures at a selected callback."""
from datastructures import StateActions


struct Actions(StateActions):
    comptime Event = Int
    var log: List[Int]
    var received: List[Int]
    var accepted: Int
    var fail_at: Int

    def __init__(out self):
        self.log = []
        self.received = []
        self.accepted = -1
        self.fail_at = -1

    def record(mut self, code: Int) raises:
        self.log.append(code)
        if code == self.fail_at:
            raise Error("action failed")

    def signal(self, event: Int) -> Int:
        return event % 10 if event >= 0 else -1

    def enter(mut self, state: Int) raises:
        self.record(100 + state)

    def leave(mut self, state: Int) raises:
        self.record(200 + state)

    def transition(mut self, rule: Int, event: Int) raises:
        self.received.append(event)
        self.record(300 + rule)

    def allow(mut self, rule: Int, event: Int) raises -> Bool:
        self.record(400 + rule)
        return self.accepted == rule

    def unmatched(mut self, event: Int) raises:
        self.record(500 + event)
