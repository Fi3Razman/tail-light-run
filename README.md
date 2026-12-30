# Tail Light Run

Two PC lighting effects for ASUS motherboards:

- **Tail light run:** a soft, steady glow, then a sudden red streak that races through the fans and cables like a car's tail lights.
- **Fan aura:** soft colours turn slowly around the fans while the cables stay one steady colour.

| Effect | Script for the real LEDs | Animated preview |
| --- | --- | --- |
| Tail light run | `tail-light.ps1` | `tail-light-preview.html` |
| Fan aura | `fan-aura.ps1` | `fan-aura-preview.html` |

Open a preview in any browser; no hardware needed.

## Requirements

- Windows with PowerShell 5.1
- An ASUS Aura USB controller with ID `0B05:1BED` and three addressable LED connectors

Tested on one PC only: an ASUS TUF GAMING B850M-PLUS WIFI7 W. Other boards may use a different protocol, so the scripts stop if they can't find this controller.

## Tail light run

Run these from the project folder:

```powershell
# Streak through the whole PC, until stopped
powershell -ExecutionPolicy Bypass -File .\tail-light.ps1 -Mode Whole

# Stop from another window; the lights stay on the steady glow
powershell -ExecutionPolicy Bypass -File .\tail-light.ps1 -Stop
```

| Mode | What it does |
| --- | --- |
| `Whole` | The streak runs through the connectors one after another |
| `Cables` | The streak skips connector 1 |
| `Together` | The streak runs through every connector at once |
| `Identify` | Shows connector 1 in red, 2 in green and 3 in blue |

| Option | Default | Meaning |
| --- | --- | --- |
| `-Glow` | `#F1DC83` | Base colour, as a colour code or raw LED values such as `"255,42,0"` |
| `-Cross` | `1.1` | Seconds the streak takes to cross |
| `-Gap` | `4` | Average seconds between streaks |
| `-Tail` | `7` | Trail length, in LEDs |
| `-Seconds` | `0` | How long to run; `0` means until stopped |
| `-Startup` | off | For starting with Windows, described below |

The connector order and LED counts match my own build. Use `Identify` to see yours, then change the `$Order`, `$Length` and `$Leds` defaults at the top of the script.

## Fan aura

```powershell
# Northern lights colours, until stopped
powershell -ExecutionPolicy Bypass -File .\fan-aura.ps1

# Stop from another window
powershell -ExecutionPolicy Bypass -File .\fan-aura.ps1 -Stop
```

| Option | Default | Meaning |
| --- | --- | --- |
| `-Colors` | `"#4DF0B4,#3F9DFF,#A45CFF"` | Three colour codes that turn around the fans |
| `-Glow` | `#F1DC83` | Steady colour for everything else |
| `-Turn` | `8` | Seconds for one full turn |
| `-Depth` | `0.55` | Light and shade around each fan, from 0 to 1 |
| `-KeepCable` | off | Keeps connector 3 steady, so the long cable stays one colour |
| `-CableLevel` | `0.6` | Brightness of the steady colour on connector 3, from 0 to 1 |
| `-Seconds` | `0` | How long to run; `0` means until stopped |
| `-Startup` | off | For starting with Windows, described below |

Parts that share a connector through a splitter get the same signal, so they can't be controlled separately. The preview shows the ideal look; on real hardware, a cable that shares LED positions with a fan shows some of the fan's colours.

The number of LEDs that turn on each connector matches my own build. To find yours, run `fan-aura.ps1 -Find` and film it: after a blue flash, it lights one LED position at a time. Every 10th is red and every other 5th is green, to make counting easier. Then change `$ring` in the script.

Only one effect runs at a time. Starting either one stops the other.

## Start with Windows

Run this once, with the path changed to where you keep the script. Use a folder path without spaces.

```powershell
Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'TailLight' -Value 'C:\Windows\System32\conhost.exe --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\Path\To\tail-light.ps1 -Mode Whole -Startup'
```

For the fan aura, use `fan-aura.ps1` in place of `tail-light.ps1` and leave out `-Mode Whole`.

The effect then runs without a window each time you sign in. `-Startup` waits 15 seconds for other lighting software to load, and is meant to reconnect if the controller drops out.

To undo it:

```powershell
Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'TailLight'
```

## How it works

The scripts send about 26 frames per second to the controller over USB HID, using its live mode. They never send a save command. Colour codes are converted to linear light first, because LEDs show screen colours paler than a monitor does.

Other lighting software, such as Armoury Crate, may take control of the same LEDs.

This is an unofficial project, not affiliated with ASUS. Use it at your own risk.
