"""Check the final state before committing pending work."""

from std.memory import ArcPointer
from datastructures import on_scope_success


def main():
    var changes = ArcPointer(0)

    def dirty() {changes} -> Bool:
        return changes[] > 0

    def commit() {changes}:
        print("committed", changes[])

    with on_scope_success(commit, condition=dirty):
        changes[] += 2
