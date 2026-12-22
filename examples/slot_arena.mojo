from datastructures import SlotArena


def main() raises:
    var tasks = SlotArena[String]()
    var old = tasks.insert("draft")
    tasks[old] = "reviewed"
    print(tasks.remove(old))
    var fresh = tasks.insert("new")
    print(tasks.contains(old), tasks[fresh], tasks.slot_count())
