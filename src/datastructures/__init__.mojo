"""Native CPU data structures supplementing the Mojo standard library."""

from .disjoint_set import DisjointSet
from .rollback_disjoint_set import RollbackDisjointSet
from .binary_search_tree import BinarySearchTree
from .red_black_tree import RedBlackTree
from .b_tree import BTree
from .ball_tree import BallTree
from .fenwick_tree import FenwickTree
from .dynamic_bitset import DynamicBitSet
from .segment_tree import SegmentTree
from .monoid import Monoid, IdempotentMonoid, IntSum, IntMin, IntMax
from .planning import (
    minimum_grid_path,
    GridPath,
    MatrixShape,
    MatrixChainPlan,
    matrix_chain,
    ChainProduct,
    Booking,
    RoomPlan,
    assign_rooms,
    WeightedJob,
    JobSchedule,
    PlanningError,
    weighted_schedule,
)
from .partitions import (
    minimum_jump_path,
    longest_palindromic_substring,
    palindrome_partition,
    squared_error_partition,
    ErrorPartition,
    PartitionError,
)
from .stream_text import (
    LineReader,
    LineRecord,
    LineEnding,
    UTF8Index,
    utf8_to_utf16,
    utf16_to_utf8,
    TranscodeStatus,
    TranscodeResult,
    UnicodePolicy,
    UTF8Validator,
    TextStreamError,
)
from .search_replace import (
    TextEdit,
    apply_text_edits,
    WildcardPattern,
    rotation_offsets,
    z_array,
    SearchError,
)
from .record_formats import (
    JSONLine,
    JSONLineWriter,
    JSONLinesReader,
    parse_ini,
    INIError,
    CSVWriter,
    CSVReader,
    CSVField,
    CSVRow,
    CSVError,
)
from .ordering import (
    merge_sorted_streams,
    select_rank_indices,
    count_inversions,
    InversionResult,
    SignedRadixScratch,
    OrderingError,
)
from .rolling import (
    TimeWindowSum,
    SlidingDistinct,
    SlidingMedian,
    WindowMedian,
    WindowPoint,
    WindowExtrema,
    SlidingExtrema,
    WindowError,
)
from .resampling import (
    leave_one_out,
    OmissionEstimate,
    bootstrap_interval,
    AliasSampler,
    AliasCell,
    Reservoir,
    ResampleError,
)
from .numerical_stability import (
    central_difference,
    DifferenceEstimate,
    scaled_norm,
    softmax,
    log_sum_exp,
    CompensatedSum,
    NumericError,
)
from .batch_processing import (
    RecordDiffer,
    RecordChange,
    ChangeKind,
    GroupedReduction,
    GroupingError,
    MergeJoin,
    ExternalRuns,
    ExternalSortReport,
    external_sort_slot_bytes,
    external_stable_sort,
)
from .image_analysis import (
    squared_distance_transform,
    NoSeeds,
    gray_erosion,
    gray_dilation,
    ImageError,
    otsu_threshold,
    otsu_from_histogram,
    binary_threshold,
    equalize_histogram,
)
from .raster import (
    bilinear_resize,
    EdgeMode,
    separable_convolution,
    SummedAreaTable,
    GrayView,
    GrayRows,
    RasterError,
)
from .signals import (
    RationalResampler,
    SignalFrame,
    short_time_features,
    ZeroEnergy,
    normalized_cross_correlation,
    FIRFilter,
    SignalError,
)
from .iterative_solvers import (
    power_iteration,
    PowerEvidence,
    PowerEstimate,
    JacobiPreconditioner,
    gmres,
    IterationError,
    IterationStatus,
    IterationResult,
    csr_matvec,
    conjugate_gradient,
)
from .linear_systems import (
    tridiagonal_solve,
    QRFactorization,
    CholeskyFactorization,
)
from .scan import inclusive_scan, exclusive_scan
from .sequences import (
    edit_script,
    EditKind,
    EditStep,
    levenshtein_distance,
    levenshtein_within,
    SequenceError,
    longest_common_subsequence,
    common_subsequence_length,
    longest_increasing_subsequence,
    increasing_subsequence_length,
)
from .streaming import (
    ByteSet,
    compact_masked,
    transform_reduce,
    dot_product,
    StreamError,
    segmented_inclusive_scan,
)
from .integer_sort import integer_sort
from .statistics import RunningStats, StatisticsError
from .telemetry import (
    TelemetryReader,
    TelemetryEvent,
    TelemetryStatus,
    TelemetryError,
)
from .time_stepping import (
    VelocityVerlet,
    DenseStep,
    Dopri5,
    StepError,
    ControlledStep,
    StepStatus,
)
from .sparse_matrix import BandedMatrix, CSRMatrix, SparseEntry
from .dense_matrix import (
    LUFactorization,
    triangular_solve,
    matmul,
    matmul_scalar,
    MatrixView,
    MatrixError,
)
from .quadrature import (
    exp_sinh,
    tanh_sinh,
    tanh_sinh_distances,
    QuadratureResult,
    QuadratureStatus,
    gauss_legendre,
    composite_trapezoid,
    QuadratureError,
)
from .interpolation import (
    BarycentricRational,
    UniformCubicSpline,
    CubicHermite,
    BilinearGrid,
    InterpolationError,
)
from .distributions import (
    DistributionError,
    NormalDistribution,
    BinomialDistribution,
    PoissonDistribution,
    EmpiricalCDF,
)
from .sample_statistics import (
    spearman_correlation,
    autocorrelation,
    sample_median,
    median_absolute_deviation,
    sample_median_mad,
    population_shape,
    population_skewness,
    population_excess_kurtosis,
)
from .ordered_map import OrderedMap, MapEntry
from .ordered_multiset import OrderedMultiSet

from .graph import AdjacencyListGraph, CSRGraph, DirectedGraph
from .strongly_connected_components import (
    SCCResult,
    strongly_connected_components,
)
from .two_sat import TwoSAT
from .graph_algorithms import (
    BFSResult,
    DFSResult,
    breadth_first_search,
    depth_first_search,
    topological_order,
)
from .order_statistic_tree import OrderStatisticTree

from .hash_map import HashMap, HashEntry
from .hash_set import HashSet

from .indexed_priority_queue import IndexedPriorityQueue, PriorityEntry

from .interval_overlap_tree import IntervalOverlapTree, IntervalRecord

from .splay_tree import SplayTree

from .scapegoat_tree import ScapegoatTree

from .interval_set import IntervalSet, IntervalRange
from .interval_map import (
    IntervalMap,
    IntervalMapEntry,
    IntervalValuePolicy,
    IntIntervalSum,
)

from .heaps import (
    PriorityHeap,
    DAryHeap,
    BinomialHeap,
    FibonacciHeap,
    PairingHeap,
    SkewHeap,
)

from .priority_queue import PriorityQueue
from .bounded_queue import BoundedQueue
from .sparse_table import SparseTable
from .lazy_segment_tree import (
    LazyAction,
    LazySegmentTree,
    AffineUpdate,
    IntAffineSum,
)

from .r_tree import RTree, Box, SpatialRecord

from .avl_tree import AVLTree

from .bounds import lower_bound, upper_bound, equal_range
from .range_operations import (
    RangeError,
    first_mismatch,
    last_mismatch,
    minmax_indices,
    next_permutation,
    prev_permutation,
    rotate,
)
from .sorted_operations import (
    gather,
    inplace_merge,
    sort_subrange,
    unsorted_interval,
)
from .selection import SelectionError, nth_element, smallest_k
from .sorted_sets import (
    set_union,
    set_intersection,
    set_difference,
    set_symmetric_difference,
)
from .flat_set import FlatSet
from .flat_map import FlatMap

from .treap import Treap

from .weighted_graph_algorithms import (
    WeightedEdge,
    DijkstraResult,
    BellmanFordResult,
    bellman_ford,
    MinimumSpanningForest,
    dijkstra,
    kruskal,
)

from .maximum_flow import CapacityEdge, ResidualArc, MaxFlowResult, max_flow

from .differential_evolution import (
    ContinuousObjective,
    DEResult,
    differential_evolution,
)

from .binary_genetic_algorithm import (
    BinaryObjective,
    BinaryGAResult,
    binary_genetic_algorithm,
)

from .simulated_annealing import (
    AnnealingProblem,
    AnnealingResult,
    simulated_annealing,
)

from .nsga_ii import (
    NSGAProblem,
    NSGAResult,
    ParetoRanking,
    nsga_ii,
    pareto_ranking,
)

from .nsga_iii import nsga_iii, nsga_iii_select

from .compact_genetic_algorithm import (
    CompactGAObjective,
    CGAResult,
    compact_genetic_algorithm,
)

from .neat import (
    NEATConnection,
    NEATGenome,
    NEATInnovationTracker,
    neat_crossover,
    neat_distance,
    neat_species,
)

from .map_elites import (
    MAPElite,
    MAPElitesArchive,
    MAPElitesEvaluation,
    MAPElitesGrid,
    MAPElitesProblem,
    MAPElitesResult,
    map_elites,
)

from .genetic_programming import (
    GPNode,
    ExpressionTree,
    GPObjective,
    GPResult,
    genetic_programming,
)

from .moea_d import MOEADResult, moea_d

from .minimum_cost_flow import CostEdge, MinCostFlowResult, min_cost_flow

from .roaring_bitmap import RoaringBitmap

from .lbfgs import DifferentiableObjective, LBFGSResult, lbfgs

from .monte_carlo_tree_search import (
    MCTSProblem,
    MCTSActionStats,
    MCTSResult,
    monte_carlo_tree_search,
)

from .bayesian_optimization import (
    GPPrediction,
    GaussianProcess,
    expected_improvement,
    BayesianOptimizationResult,
    bayesian_optimization,
)

from .horspool import HorspoolPattern
from .decimal import DecimalError, parse_decimal, format_decimal
from .endian import EndianError, load_integer, store_integer, swap_byte_order
from .records import RecordCursor, RecordWriter
from .uuid import UUID, UUIDError, UUIDVariant
from .calendar import ISOWeekDate, GregorianDate, CalendarError
from .uri import URIView, URIComponent
from .url import (
    PathSegment,
    PathSegments,
    QueryPair,
    QueryPairs,
    URLError,
    percent_decode,
    percent_encode,
)
from .json_pointer import JSONPointerError, json_pointer
from .json_serializer import JSONSerializer
from .json_tree import (
    JSONDocument,
    JSONKind,
    JSONAccessError,
    JSONDuplicates,
    JSONNumbers,
)
from .json_fields import JSONFieldStream, JSONFieldPart
from .json import (
    JSONError,
    JSONToken,
    JSONTokenKind,
    JSONValidator,
    json_tokens,
    validate_json,
)
from .text_operations import (
    ascii_starts_with_ignore_case,
    ascii_ends_with_ignore_case,
    TextError,
    join_bytes,
    ascii_lower,
    ascii_lower_inplace,
    ascii_upper,
    ascii_upper_inplace,
)
from .kmp import KMPError, KMPMatcher, KMPPattern, KMPStringPattern

from .tree_queries import (
    RootedForest,
    BinaryLiftingLCA,
    PathRange,
    HeavyLightDecomposition,
    HeavyLightTree,
)

from .byte_trie import ByteTrie

from .bipartite_matching import (
    BipartiteEdge,
    BipartiteMatchingResult,
    hopcroft_karp,
)

from .floyd_warshall import FloydWarshallResult, floyd_warshall

from .small_vector import SmallVector

from .cma_es import CMAESResult, cma_es
