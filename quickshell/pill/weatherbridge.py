#!/usr/bin/env python3
"""weatherbridge.py — the forecast for the shared Pill's Weather page.

The Linux twin of pill-mac/hammerspoon/weather.lua. It asks Open-Meteo for the city
of the time zone, or for a city that was picked. Only that public city goes out: no
account, no device location. WebPill.qml starts this when Weather is opened for the
first time, so a Pill whose Weather was never opened asks nobody anything.

stdin   {"city": {name, latitude, longitude} | null}   the saved city, first
        {"action": "weather", "value": zone}   {"action": "forecast"}
        {"action": "findCity", "value": text}  {"action": "city", "value": 1-6 | "auto"}
stdout  {"call": "weatherUpdate" | "weatherChoices", "data": {...}}
        {"city": {...} | null}                 the city to save
"""
import json
import os
import sys
import time
import urllib.parse
import urllib.request

FORECAST = os.environ.get("PILL_FORECAST_URL", "https://api.open-meteo.com/v1/forecast")
SEARCH = os.environ.get("PILL_CITY_URL", "https://geocoding-api.open-meteo.com/v1/search")
FRESH_S, RETRY_S = 900, 90
FIELDS = {
    "current": "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m",
    "daily": "sunrise,sunset,temperature_2m_max,temperature_2m_min,weather_code", "timezone": "auto", "forecast_days": 5}


def say(**line):
    print(json.dumps(line), flush=True)


def fetch(url, **query):
    try:
        ask = urllib.request.Request(url + "?" + urllib.parse.urlencode(query), headers={"User-Agent": "pill-weather"})
        with urllib.request.urlopen(ask, timeout=10) as reply:
            found = json.loads(reply.read(1 << 20))
            return found if isinstance(found, dict) else None
    except (OSError, ValueError):
        return None


def place(r):
    """A city with a name and a real position, or None."""
    try:
        lat, lon = float(r["latitude"]), float(r["longitude"])
        return {"name": str(r["name"])[:80], "latitude": lat, "longitude": lon} if abs(lat) <= 90 and abs(lon) <= 180 else None
    except (KeyError, TypeError, ValueError):
        return None


class Weather:
    def __init__(self, get=fetch, clock=time.time):
        self.get, self.clock = get, clock
        self.picked = self.city = self.report = self.zone = None
        self.found, self.updated, self.tried = [], 0, 0

    def forecast(self):
        self.tried = self.clock()
        if not self.city:
            self.city = self.picked or self.zone_city()
        got = None
        if self.city:
            got = self.get(FORECAST, latitude="%.3f" % self.city["latitude"], longitude="%.3f" % self.city["longitude"], **FIELDS)
            if not (got and isinstance(got.get("current"), dict) and got["current"].get("time")
                    and isinstance(got.get("daily"), dict) and got["daily"].get("time")):
                got = None
        if got:
            self.report, self.updated = got, int(self.clock())
        more = {"report": self.report} if self.report else {}
        say(call="weatherUpdate", data={"city": self.city["name"] if self.city else "", "manual": bool(self.picked),
                                        "updated": self.updated, "offline": not got, **more})

    def zone_city(self):
        if not self.zone:
            return None
        reply = self.get(SEARCH, count=6, language="en", name=self.zone.split("/")[-1].replace("_", " ")) or {}
        return next((c for r in reply.get("results") or [] if r.get("timezone") == self.zone and (c := place(r))), None)

    def forget(self):
        self.city, self.report, self.updated = None, None, 0

    def line(self, said):
        if "city" in said:
            self.picked = place(said["city"]) if said["city"] else None
            return
        action, value = said.get("action"), said.get("value")
        if action == "weather" and isinstance(value, str):
            if value != self.zone:
                self.zone = value
                if not self.picked:
                    self.forget()
            elif self.clock() - self.tried < (FRESH_S if self.report else RETRY_S):
                return
            self.forecast()
        elif action == "forecast":
            self.forecast()
        elif action == "findCity" and isinstance(value, str) and value.strip():
            reply = self.get(SEARCH, count=6, language="en", name=value.strip()[:60]) or {}
            rows = [r for r in reply.get("results") or [] if isinstance(r, dict) and place(r)]
            self.found = [place(r) for r in rows]
            say(call="weatherChoices", data={"names": [
                f'{r["name"]}, {r.get("admin1") or r.get("country") or ""} {r.get("country_code") or ""}'.strip(" ,") for r in rows]})
        elif action == "city":
            if value == "auto":
                self.picked = None
            elif isinstance(value, int) and 1 <= value <= len(self.found):
                self.picked = self.found[value - 1]
            else:
                return
            say(city=self.picked)
            self.forget()
            self.forecast()


if __name__ == "__main__":
    weather = Weather()
    for text in sys.stdin:
        try:
            weather.line(json.loads(text))
        except (ValueError, AttributeError, TypeError, KeyError):
            print("weatherbridge: line not used", file=sys.stderr)
