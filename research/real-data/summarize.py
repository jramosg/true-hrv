#!/usr/bin/env python3
"""Inspect message counts, developer fields, session metadata, and first/last RR records of one FIT file.
Usage: python3 -B summarize.py <activity.fit>"""
import collections
import os
import sys

sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import fitdec  # noqa: E402


def main():
    if len(sys.argv) < 2:
        print("Usage: python3 -B summarize.py <activity.fit>", file=sys.stderr)
        sys.exit(1)
    path = sys.argv[1]
    msgs, dd = fitdec.decode(path)
    cnt = collections.Counter(m["name"] for m in msgs)
    print("FILE", os.path.basename(path), dict(cnt))
    print("DEV FIELDS:", sorted((k[1], v["name"], v["units"], v["native_mesg"]) for k, v in dd.items()))
    for m in msgs:
        if m["name"] == "session":
            print("SESSION f:", {k: v for k, v in m["f"].items() if v is not None})
            print("SESSION dev:", m["dev"])
        if m["name"] in ("lap", "event", "activity"):
            print(m["name"].upper(), {k: v for k, v in m["f"].items() if v is not None}, m["dev"] or "")
    recs = [m for m in msgs if m["name"] == "record"]
    print("RECORDS:", len(recs))
    t0 = recs[0]["f"]["timestamp"] if recs else None
    rr = [((m["f"]["timestamp"] - t0) if t0 is not None else 0, m["dev"].get("rr_interval"), m["f"].get("heart_rate")) for m in recs]
    print("first 12:", rr[:12])
    print("last 12:", rr[-12:])


if __name__ == "__main__":
    main()
