"""Keep a registration order for each event, including repeated entries."""

from datastructures import HashMultiMap


def main() raises:
    var registrations = HashMultiMap[String, Int, probe_width=16]()
    registrations.insert("track", 12)
    registrations.insert("field", 7)
    registrations.insert("track", 9)
    registrations.insert("track", 12)
    print(len(registrations), registrations.distinct())
    for runner in registrations.values("track"):
        print(runner)
    var starters = registrations.pop_all("track")
    print(len(starters), registrations.count("track"))
