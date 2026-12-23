from datastructures import OrderedIndex


def main() raises:
    var tabs = OrderedIndex[String, Int]()
    _ = tabs.insert("home", 1)
    _ = tabs.insert("work", 2)
    tabs.to_front(tabs.handle("work"))
    print(tabs.keys())
    print(tabs.insert("home", 3))
