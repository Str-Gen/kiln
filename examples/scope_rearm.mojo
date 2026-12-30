"""Reuse an action only when another cleanup is requested."""

from datastructures import on_scope_exit


def main():
    var events = List[Int]()

    def flush() {mut events}:
        events.append(1)

    var g = on_scope_exit(flush)
    with g as state:
        state.disarm()
        state.arm()
    with g:
        pass
    g.arm()
    with g:
        pass
    _ = g^
    print(events)
