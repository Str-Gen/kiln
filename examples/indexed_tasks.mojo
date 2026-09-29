"""Reschedule and cancel tasks using reusable dense IDs."""
from datastructures import IndexedPriorityQueue


def main() raises:
    var tasks = IndexedPriorityQueue[Int](8)
    tasks.insert(3, 40)
    tasks.insert(1, 20)
    tasks.insert(5, 20)
    tasks.change_priority(3, 10)
    _ = tasks.remove(5)
    while len(tasks):
        var task = tasks.pop_min()
        print("task", task.id, "priority", task.priority)
