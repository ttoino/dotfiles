import json
import os
import sys
import urllib.parse
import urllib.request

if len(sys.argv) != 5:
    sys.exit(
        "usage: oauth-token.py <token-url> <client-id-file> <client-secret-file> <refresh-token-file>"
    )


def read(path):
    with open(os.path.expanduser(os.path.expandvars(path))) as f:
        return f.read().strip()


data = urllib.parse.urlencode(
    {
        "grant_type": "refresh_token",
        "client_id": read(sys.argv[2]),
        "client_secret": read(sys.argv[3]),
        "refresh_token": read(sys.argv[4]),
    }
).encode()

with urllib.request.urlopen(sys.argv[1], data) as response:
    print(json.load(response)["access_token"])
