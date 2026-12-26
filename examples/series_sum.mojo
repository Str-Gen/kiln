"""Track the local stopping test for two geometric series."""
from datastructures import sum_series, sum_series_columns


def main() raises:
    var result = sum_series(lambda (i: Int): 0.5 ** Float64(i), 64)
    print(result.value, result.terms, result.status)
    var data = List[Float64]()
    for i in range(64):
        data.append(Float64(0.5) ** Float64(i))
        data.append(Float64(0.25) ** Float64(i))
    for item in sum_series_columns[2](data, 2):
        print(item.value, item.terms)
