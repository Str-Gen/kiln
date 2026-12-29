"""Reject mismatched transform input even when the map is empty."""
from datastructures import (
    DenseVertexMap,
    PropertyTransform,
    transform_properties,
)


@fieldwise_init
struct _Size(Movable, PropertyTransform):
    comptime Input = String
    comptime Output = Int

    def apply(self, value: String) raises -> Int:
        return value.byte_length()


def main():
    var source = DenseVertexMap[Int]([])
    _ = transform_properties(source, _Size())
