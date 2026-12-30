# GlowCast

A native macOS **menu-bar app** to control **HyperX QuadCast 2 S** and original **QuadCast S**
(`0951:171f`) RGB lighting on macOS:
solid color (one, or separate upper and lower), brightness, and software animations (breathing, cycle, rainbow, strobe, pulse, wave,
fire, police, party).

The QuadCast 2 S has no macOS software and does **not** store color in firmware, so GlowCast
drives it continuously via IOHIDManager and runs at login. Unplug/replug auto-recovers.

## Install

1. Download `GlowCast-….zip` from the [latest release](https://github.com/rafacteixeira/GlowCast/releases/latest)
   and open it to unzip.
2. Drag **GlowCast** to your Applications folder and open it.
3. Click the `mic.fill` icon in the menu bar to pick colors, mode and brightness, and to turn on
   **Launch at login**.

Releases are signed and notarized by Apple, and run on Apple silicon and Intel Macs with macOS 13+.

This is a fork of [marekadvocate/GlowCast](https://github.com/marekadvocate/GlowCast), which created
the app. It adds the original QuadCast S, separate upper and lower colors, a color picker, and the
QuadCast S's pickup direction, mute state, volumes and a level meter.

### Build it yourself

```bash
bash Scripts/make_app.sh
open build/GlowCast.app
```

## How it works

- Device `03f0:02b5` (QuadCast 2 S controller). RGB is a HID **vendor collection**
  (usage page `0xff13`, usage `0xff00`) on interface 1 — matched by VID+PID then filtered
  by that usage pair (it is a *non-primary* usage, so primary-usage matching misses it).
- Each ~30 Hz frame sends a header packet `[0x44, 0x01, 6]` plus 6 data packets
  `[0x44, 0x02, idx, … 108 RGB triples]` via `IOHIDDeviceSetReport` (report id 0, 64 bytes).
- Verified on hardware: **write-only works** (no response reads needed) and **no Input
  Monitoring permission** was required for the signed `.app` opening the vendor collection.
- The original QuadCast S (`0951:171f`) has two color zones (upper/lower) and a different
  protocol. macOS attaches no HID driver to its lighting interface, so GlowCast sends feature
  reports through IOUSBHost, at ~18 Hz. Tapping the mic to mute turns its lights off.
- The QuadCast S reports its back knob (`05 11 <0-3>`) and tap-to-mute (`05 10 <0 muted, 1 live>`)
  as input reports, only when they change, so GlowCast shows them after the first touch. The knob
  can't be set from the Mac, and the gain dial reports nothing. The volumes come from Core Audio.
- The level meter shows the gain dial's effect instead. It needs microphone permission, listens only
  while the menu is open, and never records.
- Animations are produced in software (the device exposes only solid mode).

## Develop

```bash
bash Scripts/test.sh   # unit tests; also works without Xcode
swift build    # build the executable
bash Scripts/make_app.sh   # bundle + ad-hoc sign GlowCast.app
Scripts/release.sh 1.2 "What changed"   # sign, notarize and publish a release
```

## Screenshots

<p align="center"><img src="docs/screenshot.png" alt="GlowCast menu-bar popover" width="360"></p>

## Notes

- macOS 13+. **Not** available on the Mac App Store (the sandbox forbids this HID access) —
  distribute as a signed/notarized direct download instead.
- Protocol reverse-engineered with help from
  [Ors1mer/QuadcastRGB](https://github.com/Ors1mer/QuadcastRGB) (GPL-2.0). Credit to Ors1mer.
- Future (v2): spatial "wave" effects across individual LEDs (needs physical LED-order mapping);
  independent upper/lower zones.

## License

MIT — see [LICENSE](LICENSE). Protocol research credit: Ors1mer/QuadcastRGB.
