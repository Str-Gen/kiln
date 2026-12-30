"""Install cleanup before a resource becomes available."""

from datastructures import on_scope_exit


def main():
    var returned = 0

    def give_back() {mut returned}:
        returned += 1

    for available in [False, True]:
        with on_scope_exit(give_back, active=False) as slot:
            if available:
                slot.arm()
    print(returned)
