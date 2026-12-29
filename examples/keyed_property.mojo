"""A graph property table shared with an application dictionary."""
from datastructures import keyed_properties


def main() raises:
    var routes = Dict[String, Int]()
    routes["north"] = 4
    var costs = keyed_properties(routes)
    costs.put("south", 7)
    costs.put("north", 3)
    print(costs.get("north").value(), Bool(costs.get("east")))
    print(routes["south"], len(routes))
