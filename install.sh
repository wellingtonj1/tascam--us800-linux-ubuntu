#!/bin/bash
set -e

echo "=== Tascam US-800 Linux Audio Fix - Installer ==="
echo ""

# Check dependencies
if ! command -v alsaloop &> /dev/null; then
    echo "ERROR: alsaloop not found. Install it with: sudo apt install alsa-utils"
    exit 1
fi

if ! modinfo snd-aloop &> /dev/null 2>&1; then
    echo "ERROR: snd-aloop module not available. You may need to install linux-modules-extra:"
    echo "  sudo apt install linux-modules-extra-$(uname -r)"
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/6] Installing kernel module options..."
sudo cp "$SCRIPT_DIR/config/modprobe/tascam-us800.conf" /etc/modprobe.d/
echo "      -> /etc/modprobe.d/tascam-us800.conf"

echo "[2/6] Enabling snd-aloop on boot..."
sudo cp "$SCRIPT_DIR/config/modules-load/snd-aloop.conf" /etc/modules-load.d/
echo "      -> /etc/modules-load.d/snd-aloop.conf"

echo "[3/6] Installing WirePlumber rule..."
mkdir -p ~/.config/wireplumber/wireplumber.conf.d
cp "$SCRIPT_DIR/config/wireplumber/50-tascam-us800.conf" ~/.config/wireplumber/wireplumber.conf.d/
echo "      -> ~/.config/wireplumber/wireplumber.conf.d/50-tascam-us800.conf"

echo "[4/6] Installing PipeWire loopback sink..."
mkdir -p ~/.config/pipewire/pipewire.conf.d
cp "$SCRIPT_DIR/config/pipewire/50-tascam-loopback.conf" ~/.config/pipewire/pipewire.conf.d/
echo "      -> ~/.config/pipewire/pipewire.conf.d/50-tascam-loopback.conf"

echo "[5/6] Installing systemd service..."
mkdir -p ~/.config/systemd/user
cp "$SCRIPT_DIR/config/systemd/tascam-us800.service" ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable tascam-us800.service
echo "      -> ~/.config/systemd/user/tascam-us800.service (enabled)"

echo "[6/6] Loading modules..."
sudo modprobe snd-aloop 2>/dev/null || true
echo "      -> snd-aloop loaded"

echo ""
echo "=== Installation complete! ==="
echo ""
echo "Next steps:"
echo "  1. Restart PipeWire:  systemctl --user restart pipewire wireplumber"
echo "  2. Plug in the US-800 (with AC power connected)"
echo "  3. Wait ~3 minutes for the device to initialize"
echo "  4. Start the bridge:  systemctl --user start tascam-us800.service"
echo "  5. Select 'Tascam US-800' as your audio output in system settings"
echo ""
echo "On future boots, everything starts automatically."
