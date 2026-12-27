"""Send values directly to a writer, separating adjacent pairs."""
from datastructures import write_join


def main():
    var text = String("route: ")
    var nodes = [3, 8, 2, 17]
    write_join(text, nodes, " -> ")
    print(text)
