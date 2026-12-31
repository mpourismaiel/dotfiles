#!/usr/bin/env python3
"""Pretend NetworkManager, BlueZ, UPower and screen brightness for test_shell.py.

Only on the private bus of rig.sh. The networks and devices are made up, and every
request is written to the log, so a test can see what the Pill asked for.
"""
import json
import sys
from gi.repository import Gio, GLib

log = open(sys.argv[1], "a", buffering=1)
V = GLib.Variant
NM, BZ, SB = "org.freedesktop.NetworkManager", "org.bluez", "org.kde.ScreenBrightness"
ROOT = "/org/freedesktop/NetworkManager"
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
props, methods, made = {}, {}, {}


def say(**line):
    log.write(json.dumps(line) + "\n")


def xml(iface, values, calls, signals=""):
    p = "".join(f'<property name="{k}" type="{v.get_type_string()}" access="readwrite"/>' for k, v in values.items())
    m = "".join(f'<method name="{n}">' + "".join(f'<arg direction="in" type="{t}"/>' for t in i) + "".join(f'<arg direction="out" type="{t}"/>' for t in o) + "</method>" for n, i, o in calls)
    return f'<node><interface name="{iface}">{p}{m}{signals}</interface></node>'


def add(path, iface, values, calls=()):
    props[path, iface] = values
    info = Gio.DBusNodeInfo.new_for_xml(xml(iface, values, calls)).interfaces[0]
    made[path, iface] = bus.register_object(path, info, call, lambda _, s, p, i, n: props[p, i][n], write)


def put(path, iface, **values):
    props[path, iface].update(values)
    bus.emit_signal(None, path, "org.freedesktop.DBus.Properties", "PropertiesChanged", V("(sa{sv}as)", (iface, values, [])))


def write(_, sender, path, iface, name, value):
    say(set=name, value=value.unpack(), path=path)
    put(path, iface, **{name: value})
    if name == "Powered":
        put(path, iface, PowerState=V("s", "on" if value.unpack() else "off"))
    return True


def call(_, sender, path, iface, name, args, answer):
    done = methods.get(name)
    try:
        answer.return_value(done(path, iface, *args.unpack()) if done else None)
    except Exception as e:  # noqa: BLE001 - a test should see it, not hang
        say(error=str(e), method=name)
        answer.return_dbus_error("org.test.Error", str(e))


# ---- Wi-Fi: one open network, one with a password, one known and connected ----
DEV, W = ROOT + "/Devices/1", NM + ".Device.Wireless"
APS = [("Harbour Café <b>\"1\"</b>", 40, 0), ("Attic", 88, 0x188), ("Garden", 70, 0x188)]


def ap(n):
    return f"{ROOT}/AccessPoint/{n}"


def settings(name, locked):
    s = {"connection": {"id": V("s", name), "type": V("s", "802-11-wireless"), "uuid": V("s", f"0000-{name}")},
         "802-11-wireless": {"ssid": V("ay", name.encode()), "mode": V("s", "infrastructure")}}
    if locked:
        s["802-11-wireless-security"] = {"key-mgmt": V("s", "wpa-psk")}
    return s


conns = {ROOT + "/Settings/1": settings("Attic", True)}
ACTIVE = ROOT + "/ActiveConnection/"
serial = [1]


def activate(conn, n):
    serial[0] += 1
    path = ACTIVE + str(serial[0])
    s = conns[conn]
    add(path, NM + ".Connection.Active", {"Connection": V("o", conn), "SpecificObject": V("o", ap(n)), "Id": s["connection"]["id"], "Uuid": s["connection"]["uuid"],
        "Type": V("s", "802-11-wireless"), "Devices": V("ao", [DEV]), "State": V("u", 1), "StateFlags": V("u", 0), "Default": V("b", True)})
    put(DEV, NM + ".Device", ActiveConnection=V("o", path), State=V("u", 40))
    put(ROOT, NM, ActiveConnections=V("ao", [path]))

    def up():
        put(path, NM + ".Connection.Active", State=V("u", 2))
        put(DEV, W, ActiveAccessPoint=V("o", ap(n)))
        put(DEV, NM + ".Device", State=V("u", 100))
        return False
    GLib.timeout_add(700, up)
    return path


def add_connection(s):
    path = f"{ROOT}/Settings/{len(conns) + 1}"
    conns[path] = s
    add(path, NM + ".Settings.Connection", {"Unsaved": V("b", False), "Flags": V("u", 0), "Filename": V("s", "")}, CONN)
    put(ROOT + "/Settings", NM + ".Settings", Connections=V("ao", list(conns)))
    put(DEV, NM + ".Device", AvailableConnections=V("ao", list(conns)))
    bus.emit_signal(None, ROOT + "/Settings", NM + ".Settings", "NewConnection", V("(o)", (path,)))
    return path


def add_and_activate(path, iface, s, dev, target, *more):
    n = int(target.rsplit("/", 1)[1])
    name, _, locked = APS[n]
    secret = (s.get("802-11-wireless-security") or {}).get("psk")
    say(join=name, psk=secret)
    conn = add_connection(settings(name, locked))
    return V("(oo)", (conn, activate(conn, n)))


def activate_known(path, iface, conn, dev, target):
    say(activate=conn)
    name = conns[conn]["connection"]["id"].unpack()
    return V("(o)", (activate(conn, next(i for i, a in enumerate(APS) if a[0] == name)),))


def disconnect(path, iface, *_):
    say(disconnect=path)
    if iface == BZ + ".Device1":
        put(path, iface, Connected=V("b", False))
        return None
    put(DEV, W, ActiveAccessPoint=V("o", "/"))
    put(DEV, NM + ".Device", State=V("u", 30), ActiveConnection=V("o", "/"))
    put(ROOT, NM, ActiveConnections=V("ao", []))
    return None


CONN = [("GetSettings", "", ["a{sa{sv}}"]), ("GetSecrets", "s", ["a{sa{sv}}"]), ("Delete", "", []), ("Update", ["a{sa{sv}}"], [])]
methods.update({
    "GetDevices": lambda *_: V("(ao)", ([DEV],)), "GetAllDevices": lambda *_: V("(ao)", ([DEV],)),
    "GetAccessPoints": lambda *_: V("(ao)", ([ap(i) for i in range(len(APS))],)), "GetAllAccessPoints": lambda *_: V("(ao)", ([ap(i) for i in range(len(APS))],)),
    "RequestScan": lambda *_: say(scan=True), "ListConnections": lambda *_: V("(ao)", (list(conns),)),
    "GetSettings": lambda path, *_: V("(a{sa{sv}})", (conns[path],)), "GetSecrets": lambda *_: V("(a{sa{sv}})", ({},)),
    "AddAndActivateConnection": add_and_activate, "ActivateConnection": activate_known, "DeactivateConnection": disconnect, "Disconnect": disconnect,
    "CheckConnectivity": lambda *_: V("(u)", (4,))})
add(ROOT, NM, {"WirelessEnabled": V("b", True), "WirelessHardwareEnabled": V("b", True), "NetworkingEnabled": V("b", True), "State": V("u", 70), "Version": V("s", "1.54.0"),
    "Connectivity": V("u", 4), "ConnectivityCheckAvailable": V("b", False), "ConnectivityCheckEnabled": V("b", False), "Devices": V("ao", [DEV]), "AllDevices": V("ao", [DEV]),
    "ActiveConnections": V("ao", []), "PrimaryConnection": V("o", "/")},
    [("GetDevices", "", ["ao"]), ("GetAllDevices", "", ["ao"]), ("CheckConnectivity", "", ["u"]), ("ActivateConnection", ["o", "o", "o"], ["o"]), ("DeactivateConnection", ["o"], []),
     ("AddAndActivateConnection", ["a{sa{sv}}", "o", "o"], ["o", "o"])])
add(ROOT + "/Settings", NM + ".Settings", {"Connections": V("ao", list(conns)), "CanModify": V("b", True), "Hostname": V("s", "demo")}, [("ListConnections", "", ["ao"])])
add(ROOT + "/Settings/1", NM + ".Settings.Connection", {"Unsaved": V("b", False), "Flags": V("u", 0), "Filename": V("s", "")}, CONN)
add(DEV, NM + ".Device", {"DeviceType": V("u", 2), "Interface": V("s", "wlan0"), "HwAddress": V("s", "02:00:00:00:00:01"), "State": V("u", 30), "StateReason": V("(uu)", (30, 0)),
    "Managed": V("b", True), "Autoconnect": V("b", True), "ActiveConnection": V("o", "/"), "AvailableConnections": V("ao", list(conns)), "Capabilities": V("u", 3), "Udi": V("s", "/x"), "Real": V("b", True)}, [("Disconnect", "", [])])
add(DEV, W, {"HwAddress": V("s", "02:00:00:00:00:01"), "PermHwAddress": V("s", "02:00:00:00:00:01"), "Mode": V("u", 2), "Bitrate": V("u", 0), "ActiveAccessPoint": V("o", "/"),
    "AccessPoints": V("ao", [ap(i) for i in range(len(APS))]), "WirelessCapabilities": V("u", 0x7ff), "LastScan": V("x", 1)},
    [("GetAccessPoints", "", ["ao"]), ("GetAllAccessPoints", "", ["ao"]), ("RequestScan", ["a{sv}"], [])])
for i, (name, strength, rsn) in enumerate(APS):
    add(ap(i), NM + ".AccessPoint", {"Ssid": V("ay", name.encode()), "Strength": V("y", strength), "Flags": V("u", 1 if rsn else 0), "WpaFlags": V("u", 0), "RsnFlags": V("u", rsn),
        "Mode": V("u", 2), "Frequency": V("u", 5180), "HwAddress": V("s", f"02:00:00:00:01:0{i}"), "MaxBitrate": V("u", 54000), "Bandwidth": V("u", 80), "LastSeen": V("i", 1)})
activate(ROOT + "/Settings/1", 1)

# ---- Bluetooth: paired headphones and an unknown speaker ----
HCI = "/org/bluez/hci0"


def found(path, address, name, icon, paired):
    return {"Address": V("s", address), "Name": V("s", name), "Alias": V("s", name), "Icon": V("s", icon), "Paired": V("b", paired), "Bonded": V("b", paired), "Trusted": V("b", paired),
            "Blocked": V("b", False), "Connected": V("b", False), "Adapter": V("o", HCI), "WakeAllowed": V("b", False), "LegacyPairing": V("b", False), "UUIDs": V("as", [])}


def linked(path, iface, *_):
    say(connect=path)
    GLib.timeout_add(300, lambda: put(path, iface, Connected=V("b", True)))


def paired(path, iface, *_):
    say(pair=path)
    GLib.timeout_add(300, lambda: put(path, iface, Paired=V("b", True), Bonded=V("b", True)))


methods.update({"StartDiscovery": lambda p, i, *_: (say(discover=True), put(p, i, Discovering=V("b", True)))[2:] or None,
                "StopDiscovery": lambda p, i, *_: put(p, i, Discovering=V("b", False)), "Connect": linked, "Pair": paired,
                "GetManagedObjects": lambda *_: V("(a{oa{sa{sv}}})", ({p: {i: v for (q, i), v in props.items() if q == p} for (p, _) in props if p.startswith("/org/bluez")},))})
add(HCI, BZ + ".Adapter1", {"Address": V("s", "02:00:00:00:02:00"), "Name": V("s", "demo"), "Alias": V("s", "demo"), "Powered": V("b", True), "PowerState": V("s", "on"), "Discoverable": V("b", False),
    "DiscoverableTimeout": V("u", 0), "Pairable": V("b", True), "PairableTimeout": V("u", 0), "Discovering": V("b", False)}, [("StartDiscovery", "", []), ("StopDiscovery", "", [])])
D1 = [("Connect", "", []), ("Disconnect", "", []), ("Pair", "", []), ("CancelPairing", "", [])]
add(HCI + "/dev_1", BZ + ".Device1", found(HCI + "/dev_1", "02:00:00:00:02:01", "Desk headphones", "audio-headset", True), D1)
add(HCI + "/dev_2", BZ + ".Device1", found(HCI + "/dev_2", "02:00:00:00:02:02", "Kitchen speaker", "audio-speakers", False), D1)
add("/", "org.freedesktop.DBus.ObjectManager", {}, [("GetManagedObjects", "", ["a{oa{sa{sv}}}"])])

# ---- brightness, as PowerDevil gives it ----
LIGHT = "/org/kde/ScreenBrightness"


def light(path, iface, value, *_):
    say(brightness=value)
    put(path, iface, Brightness=V("i", value))


methods.update({"SetBrightness": light, "SetBrightnessWithContext": light})
add(LIGHT, SB, {"DisplaysDBusNames": V("as", ["display0"])})
add(LIGHT + "/display0", SB + ".Display", {"Brightness": V("i", 6000), "MaxBrightness": V("i", 10000), "IsInternal": V("b", False), "Label": V("s", "Demo screen")},
    [("SetBrightness", ["i", "u"], []), ("SetBrightnessWithContext", ["i", "u", "s"], [])])

# ---- a laptop battery ----
UP = "org.freedesktop.UPower"
CELL = {"Type": V("u", 2), "PowerSupply": V("b", True), "Percentage": V("d", 73.0), "State": V("u", 2), "IsPresent": V("b", True), "Energy": V("d", 40.0), "EnergyFull": V("d", 55.0),
        "EnergyRate": V("d", 6.0), "TimeToEmpty": V("x", 9000), "TimeToFull": V("x", 0), "IconName": V("s", "battery-good"), "NativePath": V("s", "BAT0"), "Model": V("s", "Demo"), "Capacity": V("d", 96.0),
        "ChangeRate": V("d", 0.0), "Vendor": V("s", ""), "Serial": V("s", ""), "WarningLevel": V("u", 1), "Online": V("b", False)}
methods.update({"EnumerateDevices": lambda *_: V("(ao)", (["/org/freedesktop/UPower/devices/battery_BAT0"],)), "GetDisplayDevice": lambda *_: V("(o)", ("/org/freedesktop/UPower/devices/DisplayDevice",))})
add("/org/freedesktop/UPower", UP, {"OnBattery": V("b", True), "LidIsClosed": V("b", False), "LidIsPresent": V("b", True), "DaemonVersion": V("s", "1.91.0")}, [("EnumerateDevices", "", ["ao"]), ("GetDisplayDevice", "", ["o"])])
for end in ("battery_BAT0", "DisplayDevice"):
    add("/org/freedesktop/UPower/devices/" + end, UP + ".Device", dict(CELL))
for name in (NM, BZ, SB, UP):
    Gio.bus_own_name_on_connection(bus, name, Gio.BusNameOwnerFlags.NONE, None, None)
say(up=True)
GLib.MainLoop().run()
