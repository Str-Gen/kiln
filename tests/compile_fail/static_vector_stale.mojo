"""An element view cannot outlive a structural mutation."""

from datastructures import StaticVector


def main() raises:
    var values = StaticVector[String, 2]()
    values.append("retired")
    var view = values.span()
    values.clear()
    print(view[0])
