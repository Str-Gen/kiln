"""Reorder jobs without moving payloads, then hand off a prefix."""

from datastructures import LinkedDeque


def main() raises:
    var pending = LinkedDeque[String]()
    var a = pending.append("compile")
    var b = pending.append("test")
    var c = pending.append("format")
    pending.splice_before(a^, c^, None)
    var running = LinkedDeque[String]()
    var first = pending.front_key()
    var jobs = running.transfer_before(None, pending, first, b.copy())
    print(running[jobs[0]], running[jobs[1]])
    print(pending[b])
