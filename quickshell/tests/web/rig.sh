#!/bin/sh
# Runs one web Pill test inside a private KWin that nothing else can see: no network,
# no home folder, no real D-Bus, no real screen, only a render node for the GPU.
# usage: rig.sh <test.py> [args]    env: SIZE=1920x1080 SCALE=1 OUTPUTS=1 OUT=<folder for pictures and logs>
# Needs bubblewrap, kwin, dbus, webkit2gtk-4.1, gtk-layer-shell, python-gobject and python-pillow.
set -eu
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd); repo=$(dirname "$(dirname "$here")")
out=${OUT:-$(mktemp -d /tmp/pill-web.XXXXXX)}; mkdir -p "$out"; out=$(CDPATH= cd -- "$out" && pwd); echo "output: $out"
gpu=; for node in /dev/dri/renderD*; do [ -e "$node" ] && [ -z "${NOGPU:-}" ] && gpu="--dev-bind $node $node" && break; done
conf=$(mktemp -d); trap 'rm -rf "$conf"' EXIT
echo "demo:x:$(id -u):$(id -g):Demo:/tmp/home:/bin/sh" > "$conf/passwd"; echo "demo:x:$(id -g):" > "$conf/group"; echo "passwd: files" > "$conf/nsswitch"
# shellcheck disable=SC2086 # $gpu is two or three words
bwrap --unshare-all --die-with-parent --new-session --clearenv \
  --ro-bind /usr /usr --symlink usr/bin /bin --symlink usr/bin /sbin --symlink usr/lib /lib --symlink usr/lib /lib64 \
  --ro-bind /etc/fonts /etc/fonts --ro-bind /etc/ld.so.cache /etc/ld.so.cache --ro-bind /sys /sys \
  --ro-bind "$conf/passwd" /etc/passwd --ro-bind "$conf/group" /etc/group --ro-bind "$conf/nsswitch" /etc/nsswitch.conf \
  --proc /proc --dev /dev $gpu --tmpfs /tmp --dir /tmp/home --perms 700 --dir /tmp/run \
  --ro-bind "$repo" /repo --bind "$out" /out --setenv OUT /out \
  --setenv HOME /tmp/home --setenv USER demo --setenv XDG_RUNTIME_DIR /tmp/run --setenv PATH /usr/bin --setenv LANG C.UTF-8 --setenv TZ Europe/Lisbon \
  --setenv XDG_DATA_DIRS /usr/share --setenv XDG_CURRENT_DESKTOP KDE --setenv NO_AT_BRIDGE 1 --setenv GIO_USE_VFS local --setenv GSETTINGS_BACKEND memory \
  --setenv KWIN_WAYLAND_NO_PERMISSION_CHECKS 1 --setenv KWIN_SCREENSHOT_NO_PERMISSION_CHECKS 1 --setenv PYTHONDONTWRITEBYTECODE 1 \
  /bin/sh /repo/tests/web/inside.sh "${SIZE:-1920x1080}" "${SCALE:-1}" "${OUTPUTS:-1}" "$@"
