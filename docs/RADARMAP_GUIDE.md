# Radar Map Image Guide

Place top-down map images in `viewer/radarmaps/` next to `UT2004-MatchIQ.html`.

**Naming convention:** lowercase map name, no path or extension from the original map name.

```
CTF-AndAction2004  →  ctf-andaction2004.jpg   (or .png)
DM-Rankin-NE2      →  dm-rankin-ne2.jpg
```

The viewer tries `.jpg` first, then `.png`, then `.jpeg`.

---

## Coordinate system

UT2004's radar map is always centred on world origin **(0, 0)**.  
`##RADARRANGE` in the log is the **half-width** of the radar in world units.

```
         +X = image TOP
              ▲
              │
  -Y ◄────(0,0)────► +Y
    (West)    │        (East)
              ▼
         -X = image BOTTOM
```

Canvas transform used by the viewer:
```
canvas_x = ( worldY / range * 0.5 + 0.5) * canvasWidth
canvas_y = (-worldX / range * 0.5 + 0.5) * canvasHeight
```

Images must be **square (1:1 aspect ratio)**.

---

## Method 1 — Export radar texture from UnrealEd (most accurate)

Maps that shipped with a radar minimap (most ONS maps, some CTF maps) have a baked radar texture.

1. Open **UnrealEd** → open the map
2. Open the **Texture Browser** (View → Texture Browser)
3. Search for a texture ending in `_Radar`, `Radar`, or `Minimap`
4. Right-click → **Export** → save as `.png` or `.bmp`
5. The texture is already correctly oriented — no rotation needed
6. Save as `mapname.jpg` in `viewer/radarmaps/`

---

## Method 2 — Top-down screenshot in UnrealEd (custom maps)

Works for any map, including custom maps with no radar texture.

1. Open **UnrealEd** → open the map
2. Click in a **3D viewport**, press **V** until you get **Top** view
3. Scroll to fit the entire map in view
4. Turn off brushes and actor icons (View → Show)
5. Screenshot the viewport and crop to **square**
6. The crop must be centred on world (0, 0) and cover ±RadarRange in both axes

**Finding RadarRange:**  
Open **Level Properties** (Edit → Level Properties → Radar Map → Custom Radar Range).  
This value is also logged as `##RADARRANGE` in your match log.

---

## Method 3 — Community sources

- **Unreal Archive** (unrealarchive.org) — map pages sometimes include top-down screenshots
- UT2004 community map databases

---

## Alignment tips

Use the viewer toolbar controls to align the image after loading:

| Control | Effect |
|---------|--------|
| **Image Scale** slider | Scale image only (data stays fixed) |
| **Rotate** slider / input | Rotate image; snaps at 0°, 90°, 180°, 270° |
| **FIT** button | Reset scale to 100%, centre the image |
| **UNLOCK** → drag | Move image freely without moving data |
| **LOCK** → drag | Pan the entire view (image + data together) |
| Mousewheel | Zoom in/out |

**Troubleshooting:**
- Data appears tiny → check `##RADARRANGE` in the log; try loading the image first, then FIT
- Image is rotated 90° → use the Rotate slider to correct
- Data is offset → UNLOCK the image and drag it into alignment, then LOCK
