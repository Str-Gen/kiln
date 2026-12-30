"""Represent each endpoint and each intervening gap by a separate bit."""
from std.memory import ArcPointer
from datastructures import IntervalBounds, ContinuousInterval


def policy(code: Int) -> IntervalBounds:
    if code == 0:
        return IntervalBounds.open
    if code == 1:
        return IntervalBounds.right_open
    if code == 2:
        return IntervalBounds.left_open
    return IntervalBounds.closed


def mask(a: Int, b: Int, code: Int) -> Int:
    # Coordinates are small integers in [-4, 4], scaled by two.
    # Odd ticks sample the gaps. Half a step omits an excluded end.
    var start = 2 * a + 8 + (1 - (code & 1))
    var stop = 2 * b + 8 + (code >> 1)
    var bits = 0
    for tick in range(start, stop):
        bits |= 1 << tick
    return bits


def cases() -> List[Tuple[ContinuousInterval[Int], Int]]:
    var out = List[Tuple[ContinuousInterval[Int], Int]]()
    for a in range(-4, 5):
        for b in range(-4, 5):
            for code in range(4):
                out.append(
                    (
                        ContinuousInterval(2 * a, 2 * b, policy(code)),
                        mask(a, b, code),
                    )
                )
    return out^


def samples(x: ContinuousInterval[Int]) -> Int:
    var bits = 0
    for tick in range(17):
        if (tick - 8) in x:
            bits |= 1 << tick
    return bits


@fieldwise_init
struct Endpoint(Comparable, Copyable, Movable):
    var rank: Int
    var copies: ArcPointer[Int]

    def __init__(out self, *, copy: Self):
        self.rank = copy.rank
        self.copies = copy.copies.copy()
        self.copies[] += 1

    def __lt__(self, other: Self) -> Bool:
        return self.rank < other.rank

    def __eq__(self, other: Self) -> Bool:
        return self.rank == other.rank
