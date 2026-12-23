"""Remove two copies of a link on separate ticks."""
from datastructures import (
    ConnectivityEvent,
    ConnectivityOp,
    offline_connectivity,
)


def main() raises:
    comptime E = ConnectivityEvent
    comptime Op = ConnectivityOp
    var log: List[E] = [
        E(Op.add, 0, 1),
        E(Op.add, 1, 0),
        E(Op.add, 1, 2),
        E(Op.remove, 0, 1),
        E(Op.query, 0, 2),
        E(Op.remove, 1, 0),
        E(Op.query, 0, 2),
    ]
    for answer in offline_connectivity(3, log):
        print(answer.time, answer.connected, answer.component_count)
