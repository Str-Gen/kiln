from datastructures import FlatMultiMap


def main() raises:
    var events = FlatMultiMap[Int, String]()
    events.insert(9, "open")
    events.insert(9, "arrive")
    for i in range(events.lower_rank(9), events.upper_rank(9)):
        print(events[i].value)
    events.erase(0, len(events))
    print(events.lower_rank(9))
