from datastructures import DenseSlotMap


def main() raises:
    var tasks = DenseSlotMap[String]()
    var a = tasks.insert("done")
    var b = tasks.insert("pending")
    print(tasks.remove(a))
    print(tasks.index(b), tasks[b])  # moved to row zero, same key
    for value in tasks.values():
        print(value)
