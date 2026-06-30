# Tascam US-800 Linux Audio Fix

Get the Tascam US-800 audio interface working on Linux (Ubuntu/Debian with PipeWire).

## The Problem

The Tascam US-800 uses USB Audio Class 2.0 (UAC2), but its firmware has a buggy implementation of UAC2 control requests. On Linux:

- The `snd_usb_audio` driver tries to query mixer controls and clock sources via USB control transfers
- Every single control request **times out** (~5 seconds each), taking ~3 minutes total during device initialization
- When PipeWire tries to configure the clock rate, the failed USB control requests **corrupt the device's internal state**
- After corruption, even direct ALSA playback stops working — the device needs a full power cycle to recover

The device works fine in Windows because the Windows driver knows exactly which control requests to send (or avoids the broken ones entirely).

## The Solution

We bypass PipeWire's direct management of the US-800 using an **ALSA loopback bridge**:

```
┌──────────────┐     ┌──────────────┐     ┌──────────────┐     ┌──────────┐
│  Application │ ──▶ │   PipeWire   │ ──▶ │ ALSA Loopback│ ──▶ │  US-800  │
│  (browser,   │     │  (manages    │     │  (virtual    │     │ (hw:US800│
│   DAW, etc.) │     │   loopback)  │     │   soundcard) │     │  direct) │
└──────────────┘     └──────────────┘     └──────────────┘     └──────────┘
                                                │                    ▲
                                                └── alsaloop ────────┘
```

1. **PipeWire is blocked** from touching the US-800 (WirePlumber rule)
2. **ALSA loopback** (`snd-aloop`) acts as a virtual soundcard that PipeWire sees as "Tascam US-800"
3. **`alsaloop`** runs in the background, forwarding audio from the loopback to `hw:US800` using direct ALSA (which works perfectly)
4. **Kernel module flags** (`ignore_ctl_error=1 skip_validation=1`) prevent the driver from crashing on the broken mixer controls

## Requirements

- Linux with kernel 5.x+ (tested on 6.8)
- PipeWire + WirePlumber (default on Ubuntu 22.04+)
- `alsa-utils` package (provides `alsaloop` and `speaker-test`)
- `snd-aloop` kernel module (usually included with the kernel)

## Installation

### Automatic

```bash
git clone https://github.com/YOUR_USERNAME/tascam-us800-linux.git
cd tascam-us800-linux
chmod +x install.sh
./install.sh
```

### Manual

1. **Copy the kernel module config:**

```bash
sudo cp config/modprobe/tascam-us800.conf /etc/modprobe.d/
sudo cp config/modules-load/snd-aloop.conf /etc/modules-load.d/
```

2. **Copy WirePlumber rule** (blocks PipeWire from managing the US-800):

```bash
mkdir -p ~/.config/wireplumber/wireplumber.conf.d
cp config/wireplumber/50-tascam-us800.conf ~/.config/wireplumber/wireplumber.conf.d/
```

3. **Copy PipeWire config** (creates the loopback sink):

```bash
mkdir -p ~/.config/pipewire/pipewire.conf.d
cp config/pipewire/50-tascam-loopback.conf ~/.config/pipewire/pipewire.conf.d/
```

4. **Install the systemd service** (runs alsaloop automatically):

```bash
mkdir -p ~/.config/systemd/user
cp config/systemd/tascam-us800.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable tascam-us800.service
```

5. **Load the modules now** (or reboot):

```bash
sudo modprobe snd-aloop
sudo modprobe snd_usb_audio ignore_ctl_error=1 skip_validation=1
```

6. **Restart PipeWire:**

```bash
systemctl --user restart pipewire wireplumber
```

## After Installation

- The US-800 takes **~3 minutes** to initialize after plugging in or booting (mixer control timeouts — this is normal)
- Once ready, "Tascam US-800" will appear as an audio output in your system settings
- Select it as your output device and audio will play through the US-800
- The `alsaloop` service auto-restarts if the device is unplugged/replugged

## Uninstallation

```bash
chmod +x uninstall.sh
./uninstall.sh
```

Or manually:

```bash
systemctl --user disable --now tascam-us800.service
rm ~/.config/systemd/user/tascam-us800.service
rm ~/.config/wireplumber/wireplumber.conf.d/50-tascam-us800.conf
rm ~/.config/pipewire/pipewire.conf.d/50-tascam-loopback.conf
sudo rm /etc/modprobe.d/tascam-us800.conf
sudo rm /etc/modules-load.d/snd-aloop.conf
systemctl --user daemon-reload
systemctl --user restart pipewire wireplumber
```

## Troubleshooting

### No sound after boot
The US-800 needs ~3 minutes to initialize. Check if the card has appeared:
```bash
cat /proc/asound/cards | grep US800
```

If not, wait a bit longer. You can watch the progress:
```bash
journalctl -k -f | grep "US-800"
```

### Device stops working after a while
The device may have entered a bad state. Power cycle it (unplug USB + AC adapter, wait 10s, replug AC first, then USB) and wait for reinitialization.

### alsaloop not running
```bash
systemctl --user status tascam-us800.service
```

If it failed, the US-800 may not be ready yet. It will auto-retry every 10 seconds.

### Verify direct ALSA works
Stop PipeWire and test directly:
```bash
systemctl --user stop pipewire.socket pipewire-pulse.socket pipewire pipewire-pulse wireplumber
speaker-test -D hw:US800 -c 6 -r 48000 -F S32_LE -l 1 -t sine
```

## Technical Details

The US-800's USB descriptors reveal the issue:
- **USB Audio Class 2.0** with protocol version 32
- **Mixer units 30, 31, 32** have malformed descriptors ("junk at end of descriptor")
- **Clock source** control requests (GET_CUR, GET_RANGE, SET_CUR) all time out
- The device has a secondary **UAC1 control interface** (interface 3) that conflicts with the UAC2 one (interface 0)
- A **DFU interface** (interface 5) suggests the device supports firmware updates

The kernel driver `snd_usb_audio` sends dozens of control requests during probe, each timing out after 5 seconds. With `ignore_ctl_error=1`, these errors are non-fatal and the card is eventually created. With `skip_validation=1`, descriptor validation is skipped to avoid issues with the malformed mixer units.

## Contributing

If you find improvements or get this working on other distros, PRs are welcome!

## License

MIT
