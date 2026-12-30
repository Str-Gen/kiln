"""Owned DOT port spelling, independent of node identity."""
from .dot_defaults import _DOTInput
from .dot_tokens import DOTError, DOTTokenKind


@fieldwise_init
struct DOTPort(Copyable, Movable):
    """One suffix ID and optionally a second. Copies own both names.

    A single ID can denote a port or a compass point. No layout is
    needed to retain it. Copying is linear in the string lengths.
    """

    var name: String
    var compass: Optional[String]


@fieldwise_init
struct DOTEndpoint(Copyable, Movable):
    """An owned node ID and possible port. Copying duplicates all text."""

    var name: String
    var port: Optional[DOTPort]


def _endpoint[
    width: Int, o: ImmOrigin
](
    mut stream: _DOTInput[width, o], var name: String
) raises DOTError -> DOTEndpoint:
    if stream.current.kind != DOTTokenKind.colon:
        return DOTEndpoint(name^, None)
    _ = stream.take()
    var port = stream.name()
    var compass: Optional[String] = None
    if stream.current.kind == DOTTokenKind.colon:
        _ = stream.take()
        compass = stream.name()
    return DOTEndpoint(name^, DOTPort(port^, compass^))


def read_dot_endpoint[
    o: ImmOrigin, //, width: Int = 1
](text: StringSpan[o]) raises DOTError -> DOTEndpoint:
    """Parse one complete DOT endpoint in O(1 + bytes) work and space.

    Use DOTLexer widths. Reject missing names and trailing tokens by
    byte offset. The returned names are independent of the source.
    """
    var stream = _DOTInput[width, o](text)
    var name = stream.name()
    var result = _endpoint(stream, name^)
    stream.expect(DOTTokenKind.end)
    return result^
