"""Read-only Atlas connectivity check. Never prints the URI or exception text."""

import os
import sys

from pymongo import MongoClient
from pymongo.errors import OperationFailure, PyMongoError


uri = os.environ.get("MONGODB_URI")
if not uri:
    print("PING_FAILED MISSING_URI")
    sys.exit(2)

try:
    with MongoClient(uri, serverSelectionTimeoutMS=10000) as client:
        client.admin.command("ping")
except OperationFailure:
    print("PING_FAILED AUTH_OR_PERMISSION")
    sys.exit(1)
except PyMongoError as exc:
    detail = str(exc).lower()
    if "authentication failed" in detail:
        reason = "AUTH"
    elif "ssl" in detail or "tls" in detail or "certificate" in detail:
        reason = "TLS"
    elif "timed out" in detail or "timeout" in detail:
        reason = "TIMEOUT"
    elif "connection refused" in detail:
        reason = "CONNECTION_REFUSED"
    else:
        reason = type(exc).__name__.upper()
    print(f"PING_FAILED {reason}")
    sys.exit(1)

print("PING_OK")

try:
    with MongoClient(uri, serverSelectionTimeoutMS=10000) as client:
        client.get_default_database().command("buildInfo")
except PyMongoError as exc:
    print(f"BUILDINFO_FAILED {type(exc).__name__.upper()}")
    sys.exit(1)

print("BUILDINFO_OK")
