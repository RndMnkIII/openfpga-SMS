# Analogizer: controllers and light guns in the SMS core

Covers the Master System, Game Gear and SG-1000 cores. The drawings show the Pocket control
each physical button gives; what that control does in the game is in the
[last section](#what-each-pocket-control-does-in-the-game).

There are two separate ways of reading an original controller:

- **SEGA SNAC**, for Master System pads, Mega Drive pads and the Light Phaser: chosen in the
  core menu.
- **Generic SNAC**, for DB15, NES, SNES, PC Engine, PlayStation and N64 pads: chosen in
  `analogizer.bin`, as in any other core.

The label on each drawing is the position of the Analogizer **A/B switch** that controller needs.

## All controllers

| Controller | A/B switch | How to select it | Works in | Players |
| :--------- | :--------: | :--------------- | :------- | :-----: |
| DB15 arcade stick | **A** | 0x01 (0x09 fast) | This core | 2 |
| NES pad | **A** | 0x02 | This core | 2 |
| NES Zapper | **A** | NES adapter; `analogizer.bin` type NES (0x02); core menu `Use Zapper` > `SNAC Zapper` | [openfpga-NES-Analogizer](https://github.com/RndMnkIII/openfpga-NES-Analogizer) | — |
| SNES pad | **A** | 0x03 (0x0B swaps A,B<->X,Y) | This core | 2 |
| Master System pad | **B** | DB9 adapter; core menu `SEGA SNAC` > `SMS/Light Phaser SNAC` | This core | 1 |
| Mega Drive / Genesis, 3 and 6 buttons | **B** | DB9 adapter + Genesis harness; core menu `SEGA SNAC` > `Genesis SNAC` | This core | 1 |
| Light Phaser | **B** | DB9 adapter; core menu `SEGA SNAC` > `SMS/Light Phaser SNAC` | This core | 1 |
| PC Engine, 2 and 6 buttons | **A** | 0x04 / 0x05 | This core | 1 |
| PC Engine multitap | **A** | 0x06 | This core | 2 |
| PlayStation, digital (125 / 250 kHz) | **B** | 0x10 / 0x11 | This core | 2 |
| PlayStation, analog (125 / 250 kHz) | **B** | 0x12 / 0x13 | This core | 2 |
| Nintendo 64 | **A** | 0x15 (N64 SNAC board and harness) | This core | 2 |
| G-Con 45 | **B** | PSX adapter + sync cable; core menu `Analogizer: Controllers` | [openfpga-PlayStation](https://github.com/GuardianSoul/openfpga-PlayStation/releases/tag/v0.6.2) 0.6.2 | — |

Values such as 0x01 are the controller type in `analogizer.bin`.
Light guns need a CRT fed by the Analogizer at 15 kHz: they do not work on LCD screens or with the 31 kHz (scandoubler) output.

## SEGA SNAC settings

- One controller. It is **player 1**, or player 2 when the SNAC assignment in `analogizer.bin`
  starts at player 2. The other player keeps the normal Pocket controls.
- Unplug the controller before changing the option.
- While a SEGA option is chosen, the generic controller type in `analogizer.bin` is ignored.
- Pause comes from the pad (see each drawing); the Pocket's START also pauses.
- `Enable Analogizer` must be `On`.

## Generic SNAC settings

Set the controller type and the player assignment with
[**Analogizer Configurator**](https://github.com/RndMnkIII/AnalogizerConfigurator) or
**Analogizer Toolbox** (the Pocket core that does it without a computer), and leave the core
menu `SEGA SNAC` in `Off`.

## Drawings

### DB15 (arcade stick)

<img src="docs/analogizer/pad_db15.svg" width="640" alt="DB15 arcade stick mapping">

### NES

<img src="docs/analogizer/pad_nes.svg" width="640" alt="NES pad mapping">

### NES Zapper

Not read by this core: it works in [openfpga-NES-Analogizer](https://github.com/RndMnkIII/openfpga-NES-Analogizer).

<img src="docs/analogizer/gun_zapper.svg" width="640" alt="NES Zapper controls">

### SNES

<img src="docs/analogizer/pad_snes.svg" width="640" alt="SNES pad mapping">

With the type `SNES A,B<->X,Y` the face buttons are swapped in pairs: SNES X gives A, Y gives B,
A gives X and B gives Y.

### Master System pad

<img src="docs/analogizer/pad_sms.svg" width="640" alt="Master System pad mapping">

### Mega Drive / Genesis, 3 buttons

<img src="docs/analogizer/pad_md3.svg" width="640" alt="Mega Drive 3-button pad mapping">

### Mega Drive / Genesis, 6 buttons

<img src="docs/analogizer/pad_md6.svg" width="640" alt="Mega Drive 6-button pad mapping">

The 3 or 6-button pad is detected automatically.

### Light Phaser

<img src="docs/analogizer/gun_phaser.svg" width="640" alt="Light Phaser controls">

The gun has no pause: use a game that does not need it.

### PC Engine / TurboGrafx-16, 2 buttons

<img src="docs/analogizer/pad_pce2.svg" width="640" alt="PC Engine 2-button pad mapping">

### PC Engine, 6 buttons

<img src="docs/analogizer/pad_pce6.svg" width="640" alt="PC Engine 6-button pad mapping">

### PlayStation (DualShock / DualShock 2)

<img src="docs/analogizer/pad_psx.svg" width="640" alt="PlayStation pad mapping">

In the analog types the directions come from the left stick; in the digital types, from the D-pad.

### Nintendo 64

<img src="docs/analogizer/pad_n64.svg" width="640" alt="Nintendo 64 pad mapping">

Up to two pads, one data wire each, on the N64 SNAC board. The stick also works as the D-pad.
Only the directions, A, B and START reach the game.

### G-Con 45

Not read by this core: it works in [openfpga-PlayStation](https://github.com/GuardianSoul/openfpga-PlayStation/releases/tag/v0.6.2) 0.6.2.

<img src="docs/analogizer/gun_guncon.svg" width="640" alt="G-Con 45 controls">

## DB9 wiring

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

## What each Pocket control does in the game

| Pocket control | Game |
| :------------- | :--- |
| D-pad | D-pad |
| B | Button 1 |
| A | Button 2 |
| START | Pause (Master System, SG-1000) / Start (Game Gear) |
| SELECT | Console Reset button (Master System only; not used while `Enable Analogizer` is `On`) |

X, Y, L1, R1, L2 and R2 are not used.
