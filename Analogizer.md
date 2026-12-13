# Analogizer: controllers and light guns in the SMS core

Covers the Master System, Game Gear and SG-1000 cores. The drawings show the Pocket control
each physical button gives; what that control does in the game is in the
[last section](#what-each-pocket-control-does-in-the-game).

There are two separate ways of reading an original controller:

- **SEGA SNAC**, for Master System pads, Mega Drive pads and the Light Phaser: chosen in the
  core menu.
- **Generic SNAC**, for DB15, NES, SNES, PC Engine and PlayStation pads: chosen in
  `analogizer.bin`, as in any other core.

## SEGA SNAC

Core menu `SEGA SNAC`:

| Option | Controllers | SNAC adapter | A/B switch |
| :----- | :---------- | :----------- | :--------: |
| `SMS/Light Phaser SNAC` | Master System pad or Light Phaser | DB9 | B |
| `Genesis SNAC` | Mega Drive / Genesis 3 and 6-button pads | DB9 + Genesis harness | B |

- One controller, always **player 1**. Player 2 keeps the normal Pocket controls.
- Unplug the controller before changing the option.
- In these modes the Pocket's START does not pause: use the pad (see each drawing).
- Leave the generic SNAC controller type disabled in `analogizer.bin`. Otherwise the core still
  takes SELECT (console reset) from the generic decoder, which reads the same pins.

### Master System pad

<img src="docs/analogizer/pad_sms.svg" width="640" alt="Master System pad mapping">

### Mega Drive / Genesis, 3 buttons

<img src="docs/analogizer/pad_md3.svg" width="640" alt="Mega Drive 3-button pad mapping">

### Mega Drive / Genesis, 6 buttons

<img src="docs/analogizer/pad_md6.svg" width="640" alt="Mega Drive 6-button pad mapping">

The 3 or 6-button pad is detected automatically.

### Light Phaser

<img src="docs/analogizer/gun_phaser.svg" width="640" alt="Light Phaser controls">

The gun has no pause: use a game that does not need it. Light guns need a CRT fed by the Analogizer at 15 kHz: they do not work on LCD screens or with the 31 kHz (scandoubler) output.

### DB9 wiring

What the core expects between the DB9 connector and the USB 3 SNAC port. The Genesis harness
is the pass-through that swaps `TX-` and `RX+`.

| DB9 pin | Signal | SMS / Light Phaser | Genesis (with harness) |
| :-----: | :----- | :----------------- | :--------------------- |
| 1 | Up | D- | D- |
| 2 | Down | D+ | D+ |
| 3 | Left | RX- | RX- |
| 4 | Right | GND_DRAIN | GND_DRAIN |
| 6 | TL (1 / trigger / B and A) | TX- | RX+ |
| 7 | TH (light sensor / SEL) | RX+ | TX- |
| 9 | TR (2 / C and START) | TX+ | TX+ |
| 5, 8 | +5 V, GND | VBUS, GND | VBUS, GND |

## Generic SNAC

Set the controller type and the player assignment with
[**Analogizer Configurator**](https://github.com/RndMnkIII/AnalogizerConfigurator) or
**Analogizer Toolbox** (the Pocket core that does it without a computer), and leave the core
menu `SEGA SNAC` in `Off`.

| Controller type | Value | A/B switch | Players in this core |
| :-------------- | :---: | :--------: | :------------------: |
| DB15 / DB15 Fast | 0x01 / 0x09 | A | 2 |
| NES | 0x02 | A | 2 |
| SNES / SNES with A,B<->X,Y | 0x03 / 0x0B | A | 2 |
| PC Engine 2-button / 6-button | 0x04 / 0x05 | A | 1 |
| PC Engine multitap | 0x06 | A | 2 |
| PSX digital (125 / 250 kHz) | 0x10 / 0x11 | B | 2 |
| PSX analog (125 / 250 kHz) | 0x12 / 0x13 | B | 2 |

### DB15 (arcade stick)

<img src="docs/analogizer/pad_db15.svg" width="640" alt="DB15 arcade stick mapping">

### NES

<img src="docs/analogizer/pad_nes.svg" width="640" alt="NES pad mapping">

### SNES

<img src="docs/analogizer/pad_snes.svg" width="640" alt="SNES pad mapping">

With the type `SNES A,B<->X,Y` the face buttons are swapped in pairs: SNES X gives A, Y gives B,
A gives X and B gives Y.

### PC Engine / TurboGrafx-16, 2 buttons

<img src="docs/analogizer/pad_pce2.svg" width="640" alt="PC Engine 2-button pad mapping">

### PC Engine, 6 buttons

<img src="docs/analogizer/pad_pce6.svg" width="640" alt="PC Engine 6-button pad mapping">

### PlayStation (DualShock / DualShock 2)

<img src="docs/analogizer/pad_psx.svg" width="640" alt="PlayStation pad mapping">

In the analog types the directions come from the left stick; in the digital types, from the D-pad.

## Light guns in other cores

| Light gun | Core | SNAC adapter | A/B switch | How to enable it |
| :-------- | :--- | :----------- | :--------: | :--------------- |
| Light Phaser | This one (Master System) | DB9 | B | Core menu `SEGA SNAC` > `SMS/Light Phaser SNAC` |
| NES Zapper | [openfpga-NES-Analogizer](https://github.com/RndMnkIII/openfpga-NES-Analogizer) | NES | A | `analogizer.bin`: NES, `SNAC P1,P2 -> Pocket P1,P2`. Core menu `Use Zapper` > `SNAC Zapper` |
| G-Con 45 | [openfpga-PlayStation](https://github.com/GuardianSoul/openfpga-PlayStation/releases/tag/v0.6.2) 0.6.2 | PSX + sync cable | B | Core menu `Analogizer: Controllers` |

### NES Zapper

<img src="docs/analogizer/gun_zapper.svg" width="640" alt="NES Zapper controls">

### G-Con 45

<img src="docs/analogizer/gun_guncon.svg" width="640" alt="G-Con 45 controls">

Light guns need a CRT fed by the Analogizer at 15 kHz: they do not work on LCD screens or with the 31 kHz (scandoubler) output.

## What each Pocket control does in the game

| Pocket control | Game |
| :------------- | :--- |
| D-pad | D-pad |
| B | Button 1 |
| A | Button 2 |
| START | Pause (Master System, SG-1000) / Start (Game Gear) |
| SELECT | Console Reset button (Master System only) |

X, Y, L1, R1, L2 and R2 are not used.
