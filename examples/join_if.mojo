from datastructures import join_bytes_if


def main() raises:
    var fields: List[List[UInt8]] = [[65], [], [66]]
    var space: List[UInt8] = [32]
    print(
        join_bytes_if(
            fields, space, lambda (x: List[UInt8]) -> Bool: len(x) > 0
        )
    )
