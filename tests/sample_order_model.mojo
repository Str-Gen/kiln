"""Tagged keys without natural ordering and an independent stable model."""

from datastructures import SampleOrder


@fieldwise_init
struct SampleTag(ImplicitlyCopyable):
    var key: Int
    var tag: Int


struct Order[mode: Int](SampleOrder):
    comptime Key = SampleTag

    @staticmethod
    def less(a: SampleTag, b: SampleTag) -> Bool:
        comptime if Self.mode == 0:
            return a.key < b.key
        elif Self.mode == 1:
            return a.key > b.key
        else:
            return a.key % 5 < b.key % 5


def rank[mode: Int](value: Int) -> Int:
    comptime if mode == 0:
        return value
    elif mode == 1:
        return -value
    else:
        return value % 5


def ordered_model[mode: Int](mut items: List[SampleTag]):
    for i in range(1, len(items)):
        var item = items[i]
        var j = i
        while j > 0 and rank[mode](item.key) < rank[mode](items[j - 1].key):
            items[j] = items[j - 1]
            j -= 1
        items[j] = item
