"""A cursor can leave the scope that created its records."""
from datastructures import SharedTraversal


def _remaining() raises -> SharedTraversal[String]:
    var tasks: List[String] = ["plan", "build", "verify"]
    var first = SharedTraversal(tasks^)
    print(first.__next__())
    return first.copy()


def main() raises:
    var pending = _remaining()
    var retry = pending.copy()
    for task in pending:
        print(task)
    print("retry", retry[0])
