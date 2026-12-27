from datastructures import ProgressDisplay


def main() raises:
    var output = String()
    var progress = ProgressDisplay(10, output)
    progress.advance(output, 7)
    progress.advance(output, 3)
    print(output, end="")
