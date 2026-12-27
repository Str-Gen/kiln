from datastructures import on_scope_exit


def main():
    def cleanup():
        print("cleanup")

    with on_scope_exit(cleanup):
        print("work")
    with on_scope_exit(cleanup) as control:
        control.disarm()
