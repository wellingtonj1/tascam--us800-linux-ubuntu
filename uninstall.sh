#!/bin/bash
set -e

echo "=== Tascam US-800 Linux Audio Fix - Uninstaller ==="
echo ""

echo "[1/6] Stopping and disabling systemd service..."
systemctl --user disable --now tascam-us800.service 2>/dev/null || true

echo "[2/6] Removing systemd service..."
rm -f ~/.config/systemd/user/tascam-us800.service
systemctl --user daemon-reload

echo "[3/6] Removing WirePlumber rule..."
rm -f ~/.config/wireplumber/wireplumber.conf.d/50-tascam-us800.conf

echo "[4/6] Removing PipeWire loopback config..."
rm -f ~/.config/pipewire/pipewire.conf.d/50-tascam-loopback.conf

echo "[5/6] Removing kernel module configs..."
sudo rm -f /etc/modprobe.d/tascam-us800.conf
sudo rm -f /etc/modules-load.d/snd-aloop.conf

echo "[6/6] Restarting PipeWire..."
systemctl --user restart pipewire wireplumber 2>/dev/null || true

echo ""
echo "=== Uninstallation complete! ==="
echo "The US-800 will revert to default (non-working) behavior."
