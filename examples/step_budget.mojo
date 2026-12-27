from datastructures import StepBudget


def main() raises:
    var budget = StepBudget(5, 2)
    for _ in range(3):
        while budget.consume():
            print(budget.used(), budget.since_observation())
        budget.observed()
