"""Streaming DOT output. See docs/graphviz.md."""


def write_graphviz_nodes(mut writer: Some[Writer], vertex_count: Int) raises:
    """Append dense DOT node statements in order, including isolates.

    Zero does nothing. Negative counts raise before output. O(1+B)
    work for B bytes, O(1) scratch beyond the writer. No retained borrows.
    """
    if vertex_count < 0:
        raise Error("negative vertex count")
    for v in range(vertex_count):
        writer.write(v, ";\n")
