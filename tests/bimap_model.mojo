"""Observable move-only keys and equality policies for relation edits."""
from std.memory import ArcPointer
from lifetime_probe import LifetimeProbe


def collide(i: Int) -> UInt64:
    return 17


def residue(a: Int, b: Int) -> Bool:
    return a % 1000 == b % 1000


@fieldwise_init
struct Token(Movable):
    var id: Int
    var stamp: Optional[LifetimeProbe]


def same(a: Token, b: Token) -> Bool:
    return a.id == b.id


def clash(a: Token) -> UInt64:
    return 3


def token(
    id: Int, stamp: Int, drops: ArcPointer[List[Int]], moves: ArcPointer[Int]
) -> Token:
    return Token(id, LifetimeProbe(stamp, drops, moves))
