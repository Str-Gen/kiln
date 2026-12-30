"""A predicate and its action cannot both capture the same mutable origin."""

from datastructures import on_scope_exit


def main():
    var calls = 0

    def go() {mut calls} -> Bool:
        calls += 1
        return True

    def cleanup() {mut calls}:
        calls += 1

    with on_scope_exit(cleanup, condition=go):
        pass
    print(calls)
