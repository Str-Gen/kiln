from datastructures import on_scope_fail


def main():
    var rolled_back = False

    def undo() {mut rolled_back}:
        rolled_back = True

    try:
        with on_scope_fail(undo):
            raise Error("cancelled")
    except e:
        print(e)
    print(rolled_back)
