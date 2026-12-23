"""Caller-managed runs, ordered joins and incremental records."""

from datastructures import (
    RecordDiffer,
    ChangeKind,
    GroupedReduction,
    IntSum,
    MergeJoin,
    MapEntry,
    ExternalRuns,
    external_sort_slot_bytes,
    external_stable_sort,
)


@fieldwise_init
struct StringRuns(ExternalRuns, Movable):
    """Bank zero is input. Two other banks alternate as external work areas."""

    comptime Record = String
    var banks: List[List[List[String]]]

    def run_count(self, bank: Int) raises -> Int:
        return len(self.banks[bank])

    def run_length(self, bank: Int, run: Int) raises -> Int:
        return len(self.banks[bank][run])

    def read(mut self, bank: Int, run: Int, offset: Int) raises -> String:
        return self.banks[bank][run][offset].copy()

    def start_pass(mut self, bank: Int) raises:
        self.banks[bank].clear()

    def begin_run(mut self, bank: Int) raises:
        self.banks[bank].append(List[String]())

    def write(mut self, bank: Int, item: String) raises:
        var last = len(self.banks[bank]) - 1
        self.banks[bank][last].append(item.copy())


def main() raises:
    var input_runs: List[List[String]] = [
        ["kiwi", "fig"],
        [],
        ["date", "apple"],
        ["lime"],
    ]
    var banks = List[List[List[String]]]()
    banks.append(input_runs^)
    banks.append(List[List[String]]())
    banks.append(List[List[String]]())
    var store = StringRuns(banks^)
    var report = external_stable_sort(
        store, 2 * external_sort_slot_bytes[String]()
    )
    print("Sorted", store.banks[report.output_bank][0])
    print(
        "Merge passes",
        report.merge_passes,
        "peak records",
        report.peak_buffered_records,
    )

    var orders: List[MapEntry[Int, String]] = [
        MapEntry[Int, String](2, "tea"),
        MapEntry[Int, String](2, "rice"),
    ]
    var labels: List[MapEntry[Int, String]] = [
        MapEntry[Int, String](2, "local"),
        MapEntry[Int, String](2, "boxed"),
    ]
    var i = 0
    var j = 0

    def order() raises {orders, mut i} -> Optional[MapEntry[Int, String]]:
        if i == len(orders):
            return None
        i += 1
        return orders[i - 1].copy()

    def label() raises {labels, mut j} -> Optional[MapEntry[Int, String]]:
        if j == len(labels):
            return None
        j += 1
        return labels[j - 1].copy()

    var remaining = 1

    def send(key: Int, item: String, tag: String) {mut remaining} -> Bool:
        if remaining == 0:
            return False
        remaining -= 1
        print(key, item, tag)
        return True

    var join = MergeJoin[Int, String, String]()
    var credits = 4

    def proceed() {mut credits} -> Bool:
        if credits == 0:
            return False
        credits -= 1
        return True

    # Pause on receiver backpressure or a depleted work budget.
    while not join.pump(order, label, send, proceed):
        remaining = 2
        credits = 4
    print("Largest matching group on right", join.peak_right())

    comptime Sale = MapEntry[Int, Int]
    var sales: List[Sale] = [Sale(1, 12), Sale(1, 8), Sale(3, 5)]
    var totals = GroupedReduction[Int, IntSum]()
    for row in totals.feed(sales[:1]):
        print("Total", row.key, row.value)
    for row in totals.feed(sales[1:]):
        print("Total", row.key, row.value)
    var last = totals.finish()
    if last:
        print("Total", last.value().key, last.value().value)

    comptime Item = MapEntry[Int, String]
    var before: List[Item] = [Item(1, "a"), Item(2, "b")]
    var after: List[Item] = [Item(2, "B"), Item(3, "c")]
    var old_pos = 0
    var new_pos = 0

    def old_item() raises {mut old_pos, before} -> Optional[Item]:
        if old_pos == len(before):
            return None
        old_pos += 1
        return before[old_pos - 1].copy()

    def new_item() raises {mut new_pos, after} -> Optional[Item]:
        if new_pos == len(after):
            return None
        new_pos += 1
        return after[new_pos - 1].copy()

    var changes = RecordDiffer[Int, String]()
    while not changes.done():
        for change in changes.read(old_item, new_item, 1):
            if change.kind() == ChangeKind.remove:
                print("Remove", change.key)
            elif change.kind() == ChangeKind.update:
                print("Update", change.key, change.after.value())
            else:
                print("Insert", change.key, change.after.value())
