"""Override DOT defaults in a nested scope without modifying its parent."""

from datastructures import DOTDefaults, DOTScope, read_dot_attributes


def main() raises:
    var defaults = DOTDefaults()
    defaults.apply(DOTScope.node, read_dot_attributes("[color=red][shape=box]"))
    defaults.enter()
    defaults.set(DOTScope.node, "color", "blue")
    var inner = defaults.attributes(DOTScope.node)
    defaults.leave()
    var outer = defaults.attributes(DOTScope.node)
    print(inner["color"], inner["shape"], outer["color"])
