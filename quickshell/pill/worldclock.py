#!/usr/bin/env python3
# worldclock.py — read local and selected wall clocks from the system tz database.
import json
import os
import sys
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError, available_timezones

PREFERRED = (
    "America/New_York", "Europe/London", "Asia/Tokyo", "America/Los_Angeles",
    "Europe/Berlin", "Asia/Dubai", "Asia/Kolkata", "Australia/Sydney", "UTC",
)


def local_zone_name(instant):
    # Use the configured IANA city when the system supplies one, including TZ
    # overrides. Fall back to the actual abbreviation on non-symlink setups.
    explicit = os.environ.get("TZ", "").lstrip(":")
    system = Path("/etc/localtime").resolve().as_posix()
    zone = explicit or system.partition("/zoneinfo/")[2]
    return zone.rsplit("/", 1)[-1].replace("_", " ") if zone else instant.tzname()


def read_clocks(zones):
    instant = datetime.now().astimezone()
    home_offset = instant.utcoffset()
    clocks = []
    for zone in dict.fromkeys(zones):
        try:
            local = instant.astimezone(ZoneInfo(zone))
        except (ZoneInfoNotFoundError, ValueError):
            continue
        offset = int((local.utcoffset() - home_offset).total_seconds() / 60)
        hours, minutes = divmod(abs(offset), 60)
        difference = f"{'−' if offset < 0 else '+'}{hours}h"
        if minutes:
            difference += f" {minutes}m"
        day = (local.date() - instant.date()).days
        clocks.append({
            "id": zone, "name": zone.rsplit("/", 1)[-1].replace("_", " "),
            "time": local.strftime("%H:%M"),
            "note": "Yesterday" if day == -1 else "Tomorrow" if day == 1
            else local.strftime("%a %d") if day else difference,
            "light": 6 <= local.hour < 18,
        })
    return {"home": local_zone_name(instant), "clocks": clocks}


if __name__ == "__main__":
    if sys.argv[1:] == ["--list"]:
        zones = (zone for zone in sorted(available_timezones())
                 if "/" in zone and not zone.startswith(("Etc/", "SystemV/", "posix/", "right/")))
        print(json.dumps(list(dict.fromkeys((*PREFERRED, *zones)))))
    else:
        print(json.dumps(read_clocks(sys.argv[1:])))
