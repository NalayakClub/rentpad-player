# RentPad Player

![RentPad Player](docs/images/rentpad-player.svg)

The Windows app for playing a PS5 booked on [rentpad.in](https://rentpad.in). It is a changed version of [chiaki-ng](https://github.com/chiaki-ng/chiaki-ng), under the same licence (AGPL-3.0 with the OpenSSL exception). It is not made, approved or certified by Sony, and it is not supported by the chiaki-ng project: please don’t send them questions about it.

- RentPad’s screens: `gui/src/qml/rp/`. Booking link, clock and keys: `gui/src/rentpad.cpp`.
- See the screens without a PS5: `python tools/preview/render.py OUT_DIR` (needs `pip install PySide6`).
- Windows build and installer: `.github/workflows/build-windows.yml`.

The original chiaki-ng readme follows.

---


# [chiaki-ng](https://chiaki-ng.github.io/chiaki-ng/)

An open source PlayStation remote play project serving as the next-generation of Chiaki with improvements and ongoing support now that the original Chiaki project is in maintenance mode only. [Click here to see the accompanying site for documentation, updates and more](https://chiaki-ng.github.io/chiaki-ng/).

## Discord
[chiaki-ng community Discord](https://discord.gg/tAMbRuwXDH)

## Official downloads
Only download chiaki-ng from these sources:

- [GitHub Releases](https://github.com/chiaki-ng/chiaki-ng/releases)
- [Flathub](https://flathub.org/apps/io.github.streetpea.Chiaki4deck)
- winget: `winget install --id=StreetPea.chiaki-ng -e`
- Homebrew: `brew install --cask streetpea/streetpea/chiaki-ng`

Other websites offering chiaki-ng downloads, such as chiaki-ng.com, are not run by this project, and we can't vouch for the files they serve.

## Disclaimer
This project is not endorsed or certified by Sony Interactive Entertainment LLC.

Chiaki is a Free and Open Source Software Client for PlayStation 4 and PlayStation 5 Remote Play
for Linux, FreeBSD, OpenBSD, Android, macOS, Windows, Nintendo Switch and potentially even more platforms.
