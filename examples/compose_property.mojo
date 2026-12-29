"""Resolve route names before reading or editing distances."""
from datastructures import EdgePropertyMap, keyed_properties, compose_properties


def main() raises:
    var routes = Dict[String, Int]()
    routes["red"] = 1
    routes["green"] = 0
    var names = keyed_properties(routes)
    var distances = EdgePropertyMap[Int]([1, 0], [4, 9])
    var trip = compose_properties(names, distances)
    trip.put("red", 5)
    print(trip.get("red").value(), trip.get("green").value())
    print(Bool(trip.get("blue")))
