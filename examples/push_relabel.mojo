"""Certify a maximum shipment even with parallel roads."""
from datastructures import CapacityEdge, push_relabel_max_flow


def main() raises:
    comptime E = CapacityEdge
    var e: List[E] = [
        E(0, 1, 7),
        E(0, 1, 5),
        E(0, 2, 2),
        E(1, 2, 3),
        E(1, 3, 6),
        E(2, 3, 4),
    ]
    var flow = push_relabel_max_flow(4, e, 0, 3)
    var gap = push_relabel_max_flow[use_gap=True](4, e, 0, 3)
    print("shipment", flow.value)
    print("shipment with gap relabeling", gap.value)
    print("road flows", flow.edge_flows)
    print("cut", flow.cut_edge_indices)
