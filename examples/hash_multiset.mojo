from datastructures import HashMultiSet


def main() raises:
    var tickets = HashMultiSet[String]()
    tickets.insert("train")
    tickets.insert("train")
    print(tickets.erase_one("bus"))
    print(tickets.erase_all("train"), len(tickets))
