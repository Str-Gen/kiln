"""Keep a short fixed list of priorities inline."""

from datastructures import StaticVector


def main() raises:
    var tasks = StaticVector[String, 3]()
    tasks.append("compile")
    tasks.append("ship")
    tasks.insert(1, "test")
    if case .some(deferred) = tasks.try_append("archive"):
        print("deferred", deferred)
    for task in tasks:
        print(task)
    print("finished", tasks.pop(0))
