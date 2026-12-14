import base64
import hashlib
import os
import sys

password = sys.stdin.read().rstrip("\n").encode("utf-8")
salt = os.urandom(16)
dk = hashlib.pbkdf2_hmac("sha512", password, salt, 100000)
print(
    f"@ByteArray({base64.b64encode(salt).decode()}:{base64.b64encode(dk).decode()})"
)
