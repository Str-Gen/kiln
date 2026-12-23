"""Caller-managed runs, ordered joins and incremental records."""

from datastructures import (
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
