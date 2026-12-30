"""A condition used at destruction must be non-raising."""

from datastructures import on_scope_exit


def main() raises:
    def failure() raises -> Bool:
        raise Error("condition")

    def cleanup():
        pass

    with on_scope_exit(cleanup, condition=failure):
        pass
