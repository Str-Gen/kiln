from datastructures import read_graphviz, write_dot_document


def main() raises:
    var doc = read_graphviz(
        'digraph { "a:b":out -> b:in:ne [x=1] }', ports=True
    )
    print(write_dot_document[16](doc), end="")
