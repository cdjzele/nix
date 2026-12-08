# Presets website settings (localStorage) in the pupil's Chrome profile, e.g.
# Snap! in Dutch at 125%: these sites keep their settings there, and Chrome
# has no policy for it. Only settings that are missing are written, so what a
# pupil changes later stays. Run at login while Chrome is NOT running (Chrome
# locks the database).
#   site-settings.py <settings.json> <chrome profile dir>
# settings.json: {"https://snap.berkeley.edu": {"key": "value", ...}, ...}
#
# Chrome's format (LevelDB, components/services/storage/dom_storage):
#   key   "_" + origin + "\x00" + "\x01" + name   (\x01: Latin-1 text)
#   value "\x01" + value
#   "META:" + origin: protobuf {1: last modified (microseconds since 1601),
#                               2: size in bytes}
#   "VERSION": "1"
import json
import os
import sys
import time

import plyvel

settings = json.load(open(sys.argv[1]))
path = os.path.join(sys.argv[2], "Local Storage", "leveldb")
os.makedirs(path, exist_ok=True)


def varint(n):
    out = b""
    while True:
        b = n & 0x7F
        n >>= 7
        if n:
            out += bytes([b | 0x80])
        else:
            return out + bytes([b])


def latin1(s):
    return b"\x01" + s.encode("latin-1")


db = plyvel.DB(path, create_if_missing=True)
if db.get(b"VERSION") is None:
    db.put(b"VERSION", b"1")
now = int((time.time() + 11644473600) * 1_000_000)
for origin, values in settings.items():
    prefix = b"_" + origin.encode() + b"\x00"
    added = [(prefix + latin1(k), latin1(v)) for k, v in values.items()
             if db.get(prefix + latin1(k)) is None]
    if not added:
        continue
    for k, v in added:
        db.put(k, v)
        print(f"{origin}: {k[len(prefix) + 1:].decode()} = {v[1:].decode()}")
    # Size of all of this site's entries, as Chrome counts it.
    size = sum(len(k) - len(prefix) + len(v)
               for k, v in db.iterator(prefix=prefix))
    db.put(b"META:" + origin.encode(), b"\x08" + varint(now) + b"\x10" + varint(size))
db.close()
