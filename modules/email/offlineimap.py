import os


def get_secret(path):
    with open(os.path.expandvars(path)) as f:
        return f.read().strip()
