from datastructures import CategoryHistogram


def main() raises:
    var requests = CategoryHistogram[String](["GET", "POST"])
    requests.fill("GET", 3)
    requests.fill("PATCH")
    print(requests[0], requests.unknown())
