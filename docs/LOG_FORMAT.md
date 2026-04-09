# MatchIQ Log Format Reference

Log files are pipe-delimited plain text. Lines beginning with `##` are metadata headers; lines beginning with `#` are comments. All other lines are event records.

## File naming

```
MatchIQ_<MapName>_<YYYY-MM-DD_HH-MM>.log
```

Example: `MatchIQ_DM-Rankin-NE2_2026-04-08_13-21.log`

---

## Header lines

| Line | Example | Description |
|------|---------|-------------|
| `##UT2KLOGGER_V2` | — | Format version marker |
| `##MAP` | `##MAP\|DM-Rankin-NE2` | Full map URL |
| `##GAMETYPE` | `##GAMETYPE\|UTComp_ClanArena` | Game class |
| `##DATE` | `##DATE\|2026-4-8` | Match date |
| `##TIME` | `##TIME\|13:21:05` | Match start time |
| `##INTERVAL` | `##INTERVAL\|0.25` | POS snapshot interval (seconds) |
| `##RADARRANGE` | `##RADARRANGE\|8192` | Radar half-width in world units |
| `##RADARTEX` | `##RADARTEX\|None` | Radar texture reference (if any) |

---

## Event lines

All event lines share the format: `TYPE|TIME|fields...`

`TIME` is seconds since match start (float).

### MATCH
```
MATCH|0.00|START
MATCH|412.5|END
MATCH|180.0|MAPCHANGE
MATCH|WARMUP|MAPCHANGE
```
Reason values: `START`, `END`, `MAPCHANGE`, `SHUTDOWN`, `TIMEOUT`

### POS — Player position snapshot
```
POS|TIME|PlayerName|Team|X|Y|Z|Yaw|HP
```
| Field | Type | Description |
|-------|------|-------------|
| Team | int | 0=Red, 1=Blue, -1=Spectator |
| X,Y,Z | int | World coordinates (Unreal Units) |
| Yaw | int | Heading 0–65535 |
| HP | int | Current health |

### KILL
```
KILL|TIME|Killer|KillerTeam|Victim|VictimTeam|Weapon|X|Y|Z
```
X/Y/Z = victim death location. Weapon is the full class path (e.g. `XWeapons.SniperRifle`).

### DMG — Damage event
```
DMG|TIME|Attacker|AtkTeam|Victim|VicTeam|Damage|Weapon|X|Y|Z
```
X/Y/Z = hit location.

### FLAG — CTF flag event
```
FLAG|TIME|Event|Player|Team|X|Y|Z
```
Event values: `GRAB`, `DROP`, `RETURN`, `CAPTURE`

### SCORE — TAM round score change
```
SCORE|TIME|RedScore|BlueScore
```
Logged whenever `Teams[0].Score` or `Teams[1].Score` changes in-game.  
Each increment represents a round win. This is the primary source for TAM scorekeeping.

### JOIN / LEAVE
```
JOIN|TIME|PlayerName
JOIN|WARMUP|PlayerName
LEAVE|TIME|PlayerName
LEAVE|WARMUP|PlayerName
```
`WARMUP` timestamp = event occurred during warmup phase.

---

## Example log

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
JOIN|WARMUP|OPPøinics!^
JOIN|WARMUP|Azure
MATCH|0.00|START
POS|0.25|OPPøinics!^|0|1240|-3820|100|32768|100
POS|0.25|Azure|1|-2100|1540|100|16384|100
KILL|4.21|OPPøinics!^|0|Azure|1|XWeapons.SniperRifle|1180|-3790|100
DMG|4.10|OPPøinics!^|0|Azure|1|100|XWeapons.SniperRifle|1180|-3790|100
SCORE|4.21|1|0
POS|182.3|OPPøinics!^|0|800|-2000|100|49152|85
KILL|182.5|Azure|1|OPPøinics!^|0|XWeapons.ShockRifle|-200|400|50
SCORE|182.5|1|1
FLAG|210.0|GRAB|OPPøinics!^|0|1240|-3820|100
FLAG|215.5|CAPTURE|OPPøinics!^|0|2000|-4000|100
MATCH|412.5|END
```
