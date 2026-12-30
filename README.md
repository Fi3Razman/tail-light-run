# Tail Light Run

A PC lighting effect for ASUS motherboards: a soft, steady glow, then a sudden red streak that races through the fans and cables like a car's tail lights.

- `tail-light.ps1` runs the effect on the real LEDs.
- `tail-light-preview.html` is an animated preview. Open it in any browser; no hardware needed.

## Requirements

- Windows with PowerShell 5.1
- An ASUS Aura USB controller with ID `0B05:1BED` and three addressable LED connectors

Tested on one PC only: an ASUS TUF GAMING B850M-PLUS WIFI7 W. Other boards may use a different protocol, so the script stops if it can't find this controller.

## Usage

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

## Start with Windows

Run this once, with the path changed to where you keep the script. Use a folder path without spaces.

```powershell
Set-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'TailLight' -Value 'C:\Windows\System32\conhost.exe --headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File C:\Path\To\tail-light.ps1 -Mode Whole -Startup'
```

The effect then runs without a window each time you sign in. `-Startup` waits 15 seconds for other lighting software to load, and is meant to reconnect if the controller drops out.

To undo it:

```powershell
Remove-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run' -Name 'TailLight'
```

## How it works

The script sends about 26 frames per second to the controller over USB HID, using its live mode. It never sends a save command. Colour codes are converted to linear light first, because LEDs show screen colours paler than a monitor does.

Other lighting software, such as Armoury Crate, may take control of the same LEDs.

This is an unofficial project, not affiliated with ASUS. Use it at your own risk.
