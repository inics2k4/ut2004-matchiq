# UT2004 MatchIQ

A match logging and tactical analysis tool for **Unreal Tournament 2004**, built for competitive TAM (Team Arena Master), CTF, and DM gameplay.

## Components

| Component | Description |
|-----------|-------------|
| `MatchIQLogger/` | Server-side UnrealScript mutator that logs match data |
| `viewer/UT2004-MatchIQ.html` | Standalone browser viewer for analysing log files |
| `viewer/radarmaps/` | Drop your map radar images here for overlay support |

---

## MatchIQLogger — Server Mutator

Logs player positions, kills, damage, flag events, and TAM round scores to `.log` files on the server.

### What gets logged

- **POS** — Player XYZ position, yaw, and health every `LogInterval` seconds
- **KILL** — Kills with killer, victim, weapon, and death location
- **DMG** — Damage events with attacker, target, amount, and weapon
- **FLAG** — CTF flag grabs, drops, returns, and captures
- **SCORE** — TAM round score changes (red/blue rounds won), polled from `Teams[].Score`
- **MATCH** — Match start and end with reason (END / MAPCHANGE / SHUTDOWN)

### Log file format

Files are written to `UT2004\Logs\` as `MatchIQ_<MapName>_<YYYY-MM-DD_HH-MM>.log`.

```
##UT2KLOGGER_V2
##MAP|DM-Rankin-NE2
##GAMETYPE|UTComp_ClanArena
##DATE|2026-4-8
##TIME|13:21:05
##INTERVAL|0.25
##RADARRANGE|8192
##RADARTEX|None
#TYPE|TIME|DATA...
MATCH|0.00|START
POS|0.25|OPPøinics!^|0|1240|-3820|100|32768|100
KILL|4.21|OPPøinics!^|0|Azure|1|XWeapons.SniperRifle|1180|-3790|100
SCORE|4.21|1|0
DMG|8.50|Riker|1|OPPøinics!^|0|75|XWeapons.ShockRifle|-200|400|50
MATCH|412.5|END
```

### Warmup filtering

The mutator automatically ignores warmup phases. Logging begins only when UTComp/WS3SPN warmup ends (detected via `UTComp_Warmup.bWarmupEnded`). On servers without UTComp it falls back to `bWaitingToStartMatch`.

### Install

1. Place the `MatchIQLogger\` folder inside your `UT2004\` directory.
2. Compile with UCC:
   ```
   cd UT2004\System
   UCC.exe make ini=..\MatchIQLogger\make.ini
   ```
3. Copy `MatchIQLogger.ini` to `UT2004\System\`.
4. Add the mutator to your server config:
   ```ini
   [Engine.GameInfo]
   ServerActors=MatchIQLogger.MatchIQLogger
   ```
   Or launch with: `?Mutator=MatchIQLogger.MatchIQLogger`

### Configuration (`MatchIQLogger.ini`)

```ini
[MatchIQLogger.MatchIQLogger]
LogInterval=0.25       ; Position snapshot interval in seconds
bLogDamage=True        ; Log damage events
bLogPositions=True     ; Log position snapshots
bLogFlagEvents=True    ; Log CTF flag events
bLogKills=True         ; Log kills
MaxLogAgeSecs=0        ; Auto-close after N seconds (0 = disabled)
MaxLogs=100            ; Maximum log files to keep (oldest deleted first)
```

---

## UT2004-MatchIQ Viewer

A self-contained HTML file — no server or install needed. Open it directly in your browser.

### Features

- **Heatmap** — Fight hotspots from kills and damage, accumulated over the full match
- **Kills view** — Per-kill markers with victim name labels
- **Paths view** — Player movement trails (gaps at death/respawn, no teleport lines)
- **Flags view** — CTF flag event markers
- **TAM round scores** — Automatic round detection from `SCORE` log lines; falls back to gap-detection from position data
- **Timeline** — Round bands with winner colour, kill markers, round boundaries
- **Map image overlay** — Load any top-down screenshot as a background; scale, rotate, and drag to align with data
- **Zoom & pan** — Mousewheel zoom; drag to pan the whole view when locked

### Usage

1. Open `UT2004-MatchIQ.html` in a browser (Chrome/Edge recommended).
2. Drag and drop a `MatchIQ_*.log` file onto the drop zone, or click **LOAD LOG**.
3. Optionally click **LOAD IMAGE** in the toolbar to load a radar map image.

### Map image alignment

Place radar images in `viewer/radarmaps/` named after the map (lowercase, no extension):

```
viewer/radarmaps/
  dm-rankin-ne2.jpg
  ctf-andaction2004.png
```

The viewer auto-loads them when a matching log is opened. Use the **Image Scale**, **Rotate**, and drag (**UNLOCK** mode) to align the image with the data. Click **FIT** to reset to 100% scale and centred position.

See [`docs/RADARMAP_GUIDE.md`](docs/RADARMAP_GUIDE.md) for how to export radar images from UnrealEd.

---

## Supported game modes

| Mode | Score tracking | Round detection |
|------|---------------|-----------------|
| TAM / 3SPN | Rounds won (from `Teams[].Score`) | SCORE log lines |
| CTF | Flag captures | Single match |
| DM / TDM | Kills | Single match |
| Freon | Rounds won | SCORE log lines |

---

## Compatibility

- **UT2004** (v3369+)
- **UTComp / WSUTComp** — Warmup detection, TAM round scores
- **WS3SPN** — TAM and Freon game modes
- Works on dedicated and listen servers

---

## License

MIT License — see [LICENSE](LICENSE).
