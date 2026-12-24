"""Move a queued task to the head through its predecessor."""
from datastructures import ForwardList


def main() raises:
    var tasks = ForwardList[String]()
    tasks.reserve_slots(4)
    var head = tasks.before_begin()
    var fetch = tasks.push_front("fetch")
    var verify = tasks.insert_after(fetch, "verify")
    _ = tasks.insert_after(verify, "load configuration")
    tasks.splice_after(head, verify)
    ref first = tasks.value_after(head)
    first = "load saved configuration"
    for task in tasks:
        print(task)
