"""Boolean clauses of at most two literals, solved through SCCs."""

from .graph import AdjacencyListGraph, _MAX_VERTICES, _MAX_EDGES
from .strongly_connected_components import strongly_connected_components


struct TwoSAT(Copyable, Movable):
    """Own an append-only 2-CNF formula on a fixed number of variables.

    Signed one-based literals: k means x_k, -k means NOT x_k; zero is invalid.
    Internal vertex 2*(k-1) means x_k, the next vertex its negation.
    Storage/deep copy O(N+C+1) for N variables and C clauses; move O(1).
    No references escape. Underscore fields must not be modified by callers.
    """

    var _implications: AdjacencyListGraph

    def __init__(out self, variable_count: Int = 0) raises:
        """Create an unconstrained formula in O(N+1) time/space.

        Reject negative N or unrepresentable doubled vertex storage before
        multiplication/allocation. Zero variables is a satisfiable empty formula.
        """
        if variable_count < 0 or variable_count > _MAX_VERTICES // 2:
            raise Error("2-SAT variable count out of range")
        self._implications = AdjacencyListGraph(2 * variable_count)

    def variable_count(self) -> Int:
        """Return fixed N, including zero, in O(1); no mutation."""
        return self._implications.vertex_count() // 2

    def clause_count(self) -> Int:
        """Return appended clauses, including duplicates, in O(1)."""
        return self._implications.edge_count() // 2

    def _vertex(self, literal: Int) raises -> Int:
        var n = self.variable_count()
        if literal == 0 or literal < -n or literal > n:
            raise Error("2-SAT literal out of range")
        if literal > 0:
            return 2 * (literal - 1)
        return 2 * (-literal - 1) + 1

    def add_clause(mut self, first: Int, second: Int) raises:
        """Append (first OR second) in amortized O(1); worst growth O(C+1).

        Require nonzero literals within [-N,N]. Validate both and graph capacity
        before mutation. Empty formulas reject all literals. Duplicate clauses
        and tautologies are retained; (a,a) is a unit clause. No views escape.
        Allocation failure follows stdlib List behavior.
        """
        var a = self._vertex(first)
        var b = self._vertex(second)
        if self._implications.edge_count() > _MAX_EDGES - 2:
            raise Error("2-SAT clause storage is too large")
        self._implications.add_edge(a ^ 1, b)
        self._implications.add_edge(b ^ 1, a)

    def solve(self) raises -> Optional[List[Bool]]:
        """Return an owned satisfying assignment, or None exactly when UNSAT.

        Assignment[k-1] is x_k; zero variables yields Some(empty list).
        Recomputes in O(N+C+1) worst-case time and auxiliary/output space.
        Formula unchanged; results survive later clauses, moves or destruction.
        Fixed clause order is deterministic, but no minimal assignment is promised.
        Allocation follows stdlib behavior; unsatisfiability is not an exception.
        """
        var scc = strongly_connected_components(self._implications)
        var assignment = List[Bool](capacity=self.variable_count())
        for variable in range(self.variable_count()):
            var positive = scc.component_ids[2 * variable]
            var negative = scc.component_ids[2 * variable + 1]
            if positive == negative:
                return None
            assignment.append(positive > negative)
        return Optional[List[Bool]](assignment^)
