#!/bin/sh
set -eu

HOME_DIR=/home/cad
mkdir -p "$HOME_DIR/.vnc" "$HOME_DIR/designs" "$HOME_DIR/.config/solidcraft" "$HOME_DIR/.local/share/solidcraft"

if [ -n "${VNC_PASSWORD:-}" ]; then
    printf '%s\n' "$VNC_PASSWORD" | vncpasswd -f > "$HOME_DIR/.vnc/passwd"
    chmod 600 "$HOME_DIR/.vnc/passwd"
    export VNC_SECURITY="-SecurityTypes VncAuth -PasswordFile $HOME_DIR/.vnc/passwd"
else
    echo "entrypoint: VNC_PASSWORD not set; VNC has no password (ports are bound to 127.0.0.1)" >&2
    export VNC_SECURITY="-SecurityTypes None"
fi
export VNC_GEOMETRY="${VNC_GEOMETRY:-1920x1080}"

# Bind mounts may be created by Docker as root; hand them to cad (non-recursive
# for designs so we never rewrite ownership of your files).
chown cad:cad "$HOME_DIR" "$HOME_DIR/.vnc" "$HOME_DIR/.vnc/passwd" 2>/dev/null || true
chown cad:cad "$HOME_DIR/designs" "$HOME_DIR/.config" 2>/dev/null || true
chown cad:cad "$HOME_DIR/.local" "$HOME_DIR/.local/share" 2>/dev/null || true
chown -R cad:cad "$HOME_DIR/.config/solidcraft" "$HOME_DIR/.local/share/solidcraft" 2>/dev/null || true
rm -f "$HOME_DIR/.local/share/solidcraft/control/"*.pid "$HOME_DIR/.local/share/solidcraft/control/current."* 2>/dev/null || true

rm -f /tmp/.X1-lock /tmp/.X11-unix/X1
mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix
mkdir -p /tmp/runtime-cad && chown cad:cad /tmp/runtime-cad && chmod 700 /tmp/runtime-cad

exec /usr/bin/supervisord -n -c /etc/supervisor/supervisord.conf
