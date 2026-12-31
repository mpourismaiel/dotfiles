#!/bin/sh
# The part of rig.sh that runs inside the closed room: a bus and KWin, then the test.
size=$1 scale=$2 outputs=$3; shift 3
printf '%s\n' '<!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN" "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd"><busconfig><type>session</type><listen>unix:path=/tmp/run/bus</listen><policy context="default"><allow send_destination="*" eavesdrop="true"/><allow eavesdrop="true"/><allow own="*"/></policy></busconfig>' > /tmp/bus.conf
dbus-daemon --config-file=/tmp/bus.conf --fork; export DBUS_SESSION_BUS_ADDRESS=unix:path=/tmp/run/bus
mkdir -p "$HOME/.config"; printf '[KDE]\nAnimationDurationFactor=0\n' > "$HOME/.config/kdeglobals"
kwin_wayland --virtual --width "${size%x*}" --height "${size#*x}" --output-count "$outputs" --socket wl-pill --no-lockscreen --no-global-shortcuts --no-kactivities > /out/kwin.log 2>&1 &
i=0; while [ ! -S /tmp/run/wl-pill ] && [ $i -lt 100 ]; do sleep .1; i=$((i+1)); done
export WAYLAND_DISPLAY=wl-pill GDK_BACKEND=wayland QT_QPA_PLATFORM=wayland
[ "$scale" = 1 ] || { sleep 1; kscreen-doctor "output.1.scale.$scale" > /out/kscreen.log 2>&1; sleep 1; }
test=$1; shift
python3 "/repo/tests/web/$test" "$@"
