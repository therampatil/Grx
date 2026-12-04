# Real-World Simulation & Panorama Assets Guide

## Hybrid World & Branching Neighborhood Architecture
`Grx` renders a hybrid dual-viewport composite:
- **`SubViewport` (`1280×720`)**: High-resolution 360° equirectangular panorama spheres (`NearLayer` `10 m`, `MidLayer` `22 m`, `FarLayer` `44 m`, `BackstopLayer` `100 m`), dynamic day/night/weather shader (`panorama_sphere.gdshader`), autonomous 3D vehicles & traffic signals (`TrafficManager`), rain particles (`WeatherParticles`), and `TEXTURE_FILTER_NEAREST` pixel-art sprites (`CharacterSprite`, `PhotoTargets`, `AmbientProps`, `NpcManager`, `ExitMarkers`) sharing a single 3D Z-buffer for real occlusion.
- **`HudSubViewport` (`320×180`, transparent)**: Crisp pixel-art HUD, crosshair/lock-on brackets, simulation clock/weather status, interactive neighborhood minimap, optical zoom toggle (`1X / 2X / 3X`), photo album overlay, and `TitleLayer`.

The default neighborhood (`res://assets/textures/neighborhood/`) contains **10 interconnected nodes** forming a 2×2 city block loop + 2 indoor interiors (`street_w1`, `crossroads_main`, `street_e1`, `plaza_east`, `oak_north`, `cafe_interior`, `market_south`, `gallery_interior`, `park_plaza`, `alley_neon`).

Regenerate the 10-node neighborhood panoramas, 16-bit depth maps, and night emissive masks at any time with:
```bash
godot --headless --path . --script res://scripts/tools/generate_neighborhood_panoramas.gd
godot --headless --import --quit
```

## Where to Place Real Equirectangular Panoramas
Drop your final equirectangular panorama texture into:

```
res://assets/textures/
```

Currently, the main scene (`res://scenes/main.tscn`) defaults its two-node sequential corridor (`Main.node_a_panorama` ↔ `Main.node_b_panorama`, swapped onto `WorldEnvironment` → `Environment` → `Sky` → `PanoramaSkyMaterial` → `panorama`) to:

```
res://assets/textures/test_panorama_a2.png (Node A2 — start / left node)
res://assets/textures/test_panorama_b2.png (Node B2 — forward / right node, ~2 m step parallax)
```

Also retained for unrelated-backdrop A/B comparison testing:
```
res://assets/textures/test_panorama.png
res://assets/textures/test_panorama_b.png
```

### Two-Panorama Linear Corridor Layout
- Walking past the **right edge** (`+walkable_half_width_m - edge_trigger_margin_m`) of **Node A2** transitions forward to **Node B2**, spawning the character at Node B2's **left entry point** (`-(walkable_half_width_m - edge_trigger_margin_m)`).
- Walking past the **left edge** of **Node B2** transitions back to **Node A2**, spawning the character at Node A2's **right entry point**.

To swap in real panoramas without changing scene wiring, either:
1. Replace `res://assets/textures/test_panorama_a2.png` and `res://assets/textures/test_panorama_b2.png` directly (for `.png`), **or**
2. Place your `.jpg` / `.hdr` / `.exr` files in `res://assets/textures/` and assign them to `node_a_panorama` / `node_b_panorama` on the `Main` node in `scenes/main.tscn`.

### Real-Capture Pairing Requirements (Sequential Nodes)
When replacing the procedural test textures with real adjacent street/room captures:
- **Consistent Camera Height & Projection**: Both must be full `360° × 180°` equirectangular (`2:1`) captures taken at the exact same tripod/eye height and FOV.
- **Matching Horizon Height**: Keep camera roll/pitch leveled so the horizon sits at `v = 0.5` in both panoramas (otherwise the character's `ground_y` alignment shifts abruptly on swap).
- **Capture Spacing & Landmark Parallax**: Capture adjacent nodes **2–4 m apart** along the corridor so distinctive nearby landmarks shift by roughly **5–15°** between adjacent nodes (simulated in `A2 ↔ B2` with poles shifting `-30°→-27°`, `+10°→+12°`, `+50°→+54°`), and set `yaw_offset_between_nodes_degrees` if the captures' `0°` headings differ.

---

## Expected Format & Resolution

| Property | Requirement |
| --- | --- |
| **Projection** | Equirectangular 360° × 180° (`PanoramaSkyMaterial` spherical mapping) |
| **Aspect Ratio** | Strict **2:1** (`width == 2 × height`) |
| **Horizontal Wrap** | Must loop seamlessly across left (`u = 0`) and right (`u = 1`) edges |
| **Recommended Resolution** | `2048×1024` (good balance for 320×180 pixelation + fast mobile load) or `4096×2048` |
| **Minimum Resolution** | `1024×512` (below this, diagonal edges and horizon features look overly blurry before quantization) |
| **Supported Formats** | `.jpg` / `.jpeg`, `.png` (8-bit sRGB), `.hdr` / `.exr` (linear HDRI if lighting/exposure is used later) |

---

## Import & Pixel-Art Notes
- Because the game renders into a `320×180` `SubViewport` and then applies a `4×4` Bayer dither + palette quantization pass, overly high-frequency film grain or heavy JPEG compression artifacts in source panoramas can introduce noisy dithering shimmer during camera rotation. Prefer clean `.png`, high-quality `.jpg` (quality 90+), or `.hdr`/`.exr` sources.
- Regenerate the placeholder test texture at any time with:

```bash
godot --headless --path . --script res://scripts/tools/generate_test_panorama.gd
godot --headless --path . --script res://scripts/tools/generate_test_panorama_b.gd
godot --headless --path . --script res://scripts/tools/generate_sequential_panoramas.gd
```

---

## Character Sprite Assets

### Where to Place Character Sprites
Drop your character sprite sheet or idle frame into:

```
res://assets/sprites/
```

Currently, `CharacterSprite` (`Sprite3D`) in `res://scenes/main.tscn` uses:

```
res://assets/sprites/character_idle.png
res://assets/sprites/character_walk.png
```

### Expected Format, Frame Size & Pivot

| Asset | Layout & Frame Size | Pivot & Orientation |
| --- | --- | --- |
| `character_idle.png` | `192×48` px horizontal strip (`6` frames × `32×48`: `0..3` breathing, `4..5` blink) | Bottom-center (`y = height - 1` feet flush); facing camera |
| `character_walk.png` | `192×48` px horizontal strip (`6` frames × `32×48` px cells) | Bottom-center of each `32`-wide cell (`y = 47` flush); **right-facing (`+X`)** so `flip_h = true` walks left |
| `character_ready.png` | `64×48` px horizontal strip (`2` frames × `32×48` px cells) | Bottom-center; `0` neutral, `1` locked-on anticipation crouch |
| `character_turn.png` | `64×48` px horizontal strip (`2` frames × `32×48` px cells) | Bottom-center; `0` 1px horizontal squash, `1` mid-pivot turn |

**Walk strip frame order (`character_walk.png`, left-to-right):**
1. Frame `0` (`x = 0..31`): **contact-left**
2. Frame `1` (`x = 32..63`): **passing-left**
3. Frame `2` (`x = 64..95`): **high-left**
4. Frame `3` (`x = 96..127`): **contact-right**
5. Frame `4` (`x = 128..159`): **passing-right**
6. Frame `5` (`x = 160..191`): **high-right**

**Shared sprite requirements:**
- **Format**: Transparent `PNG` (`RGBA8`) with crisp pixel edges and a 1px dark outline
- **Texture Filter**: `Sprite3D.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST` (no mipmaps, no anisotropic filtering)
- **Import Settings**: `compress/mode = Lossless` (`0`), `mipmaps/generate = false`, `detect_3d/compress_to = 0`

### Replacing the Placeholders
1. Replace `res://assets/sprites/character_idle.png` (`32×48`) and/or `res://assets/sprites/character_walk.png` (`128×48`, 4 frames left-to-right) in-place, keeping `Lossless` compression, `mipmaps/generate = false`, and `detect_3d/compress_to = 0` in their `.import` files, **or**
2. Place new PNGs in `res://assets/sprites/` and assign `idle_texture` / `walk_texture` on `SubViewport/CharacterSprite` in `res://scenes/main.tscn` (updating `base_offset_texels.y` to `frame_height / 2.0` if frame height changes).
3. Regenerate the placeholder character sprites at any time with:

```bash
godot --headless --path . --script res://scripts/tools/generate_character_sprite.gd
godot --headless --path . --script res://scripts/tools/generate_walk_sprite.gd
godot --headless --path . --script res://scripts/tools/generate_prop_sprites.gd
```

---

## Parallax Prop Sprites
Three ground-anchored `Sprite3D` props sit inside `SubViewport/ParallaxProps` at `pixel_size = 0.044`, `billboard = BILLBOARD_ENABLED`, `alpha_cut = ALPHA_CUT_DISCARD`, `shaded = false`, `TEXTURE_FILTER_NEAREST`, and bottom-center pivot:

| Asset | Size | Description |
| --- | --- | --- |
| `res://assets/sprites/prop_bush.png` | `32×16` px (`2` frames × `16×16`) | Dark green foliage bush with 1px dark outline and gentle sway frame |
| `res://assets/sprites/prop_lamp.png` | `16×32` px (`2` frames × `8×32`) | Grey streetlamp post with warm-yellow / dimmed head and 1px outline |
| `res://assets/sprites/prop_marker.png` | `8×16` px | Alternating red/white road bollard with 1px outline |

All three must keep `compress/mode = Lossless` (`0`), `mipmaps/generate = false`, and `detect_3d/compress_to = 0` in their `.import` files.

---

## Photography Targets & UI Sprites (Slice 11)
Three `PhotoTarget` `Sprite3D` subjects (`pixel_size = 0.044`, `billboard = BILLBOARD_ENABLED`, `alpha_cut = ALPHA_CUT_DISCARD`, `shaded = false`, `TEXTURE_FILTER_NEAREST`, center-aligned) plus two pixel-art UI sprite strips rendered inside the `320×180` `SubViewport`:

| Asset | Size & Layout | Description |
| --- | --- | --- |
| `res://assets/sprites/target_cat.png` | `32×16` px (`2` frames) | Small amber/cream cat sitting on a slate ledge with ear/tail idle |
| `res://assets/sprites/target_umbrella.png` | `64×32` px (`2` frames) | Street vendor's rust/cream striped umbrella with gentle canopy sway |
| `res://assets/sprites/target_mural.png` | `48×24` px (`2` frames) | Painted brick fragment with shimmering teal/gold motif |
| `res://assets/sprites/target_mural_wall.png` | `64×64` px (`2` frames) | Grounded brick wall pillar with plinth, grass tufts, and shimmering mural |
| `res://assets/sprites/target_hydrant.png` | `32×28` px (`2` frames, static) | Crimson fire hydrant with brass dome/caps (`P2`) |
| `res://assets/sprites/target_cat_black.png` | `32×16` px (`2` frames) | Midnight charcoal cat with gold eyes and ear/tail idle (`P2`) |
| `res://assets/sprites/target_umbrella_blue.png` | `64×48` px (`2` frames) | Tall cobalt-blue & white striped cafe umbrella with sway (`P2`) |
| `res://assets/sprites/target_mailbox.png` | `32×32` px (`2` frames, static) | Royal-blue postal dropbox with gold crest (`P3`) |
| `res://assets/sprites/target_mural_sunset.png` | `64×64` px (`2` frames) | Cream stucco wall pillar with shimmering sunburst mural (`P3`) |
| `res://assets/sprites/target_cat_tuxedo.png` | `32×32` px (`2` frames) | Tuxedo cat on grounded wooden crate with ear/tail idle (`P3`) |
| `res://assets/sprites/target_sign_post.png` | `48×72` px (`2` frames) | Tall iron street post with flickering neon coffee sign (`P4`) |
| `res://assets/sprites/target_umbrella_green.png` | `64×48` px (`2` frames) | Tall forest-green & gold striped cafe umbrella with sway (`P4`) |
| `res://assets/sprites/target_mural_cyber.png` | `64×72` px (`2` frames) | Tall basalt wall pillar with shimmering circuit mural (`P4`) |
| `res://assets/sprites/shutter_button.png` | `48×24` px (`2` frames × `24×24`) | Pixel-art camera shutter icon (`0`: idle, `1`: pressed) |
| `res://assets/sprites/sparkle_burst.png` | `72×24` px (`3` frames × `24×24`) | Discrete 3-frame expanding pixel-art capture sparkle burst |
| `res://assets/sprites/title_button_play.png` | `48×16` px | Pixel-art cream/bevel `PLAY` button with 1px dark outline (`TitleLayer`) |
| `res://assets/sprites/title_button_continue.png` | `48×16` px | Pixel-art cream/bevel `CONTINUE` button with 1px dark outline (`TitleLayer`) |
| `res://assets/sprites/title_button_newgame.png` | `48×16` px | Pixel-art cream/bevel `NEW GAME` button with 1px dark outline (`TitleLayer`) |
| `res://assets/sprites/title_button_yes.png` | `32×16` px | Pixel-art cream/bevel `YES` confirmation button (`ConfirmRow`) |
| `res://assets/sprites/title_button_no.png` | `32×16` px | Pixel-art cream/bevel `NO` confirmation button (`ConfirmRow`) |

All twenty keep `compress/mode = 0` (Lossless), `mipmaps/generate = false`, and `detect_3d/compress_to = 0` in their `.import` files. Save progress persists as JSON (`{"version": 1, "captured": ...}`) at `user://grx_save.json` (configurable via `Main.save_path`). Regenerate the sprite assets at any time with:

```bash
godot --headless --path . --script res://scripts/tools/generate_photo_assets.gd
```

---

## Procedural 8-Bit Audio SFX (`res://assets/audio/`)
Five uncompressed 16-bit PCM mono `.wav` sound effects synthesized cleanly in-repo (`27,564 B` total, `<= 30 KB`):

| Asset | Sample Rate & Length | Synthesis Description |
| --- | --- | --- |
| `res://assets/audio/shutter_click.wav` | `22050 Hz`, `~50 ms` | Sharp mechanical ~1200 Hz square click with rapid exponential decay |
| `res://assets/audio/capture_chime.wav` | `22050 Hz`, `~130 ms` | Overlapping two-note chime (`C5 -> G5`, triangle/sine/square blend) |
| `res://assets/audio/completion_jingle.wav` | `22050 Hz`, `~220 ms` | Ascending 3-note arpeggio (`C5 -> E5 -> G5`, square wave, 5 ms soft attack) |
| `res://assets/audio/lockon_chirp.wav` | `22050 Hz`, `~40 ms` | Quiet ~2000 Hz square blip with 5 ms attack and 5 ms release |
| `res://assets/audio/corridor_complete_jingle.wav` | `11025 Hz`, `~360 ms` | Celebratory 5-note ascending arpeggio (`C5 -> E5 -> G5 -> C6 -> E6`, triangle wave + exponential decay tail) |

Regenerate and import at any time with:

```bash
godot --headless --path . --script res://tools/generate_audio.gd
godot --headless --path . --import --quit
```

---

## Real Capture Workflow

### 1. Recommended Capture Equipment & Settings
- **Hardware**: Dual-fisheye 360° camera (e.g., Insta360 X3/X4, Ricoh Theta X/Z1) on a compact monopod or chest mount, or a phone running a full `360° × 180°` spherical panorama stitch app.
- **Tripod / Eye Height**: Lock camera height consistently across all shots in a corridor (`~1.5 m` eye level matching `LookCamera` above `ground_y = -1.2`). Keep the horizon leveled horizontally (`v = 0.5`).
- **Spacing**: Capture nodes **`2–4 m` apart** along the street/sidewalk center line so midground landmarks shift smoothly (~`5–15°` per step) without losing spatial continuity.
- **Heading & Metadata**: Record GPS `(lat, lon, altitude_m)` and compass heading (`heading_deg`, degrees clockwise from North, wrapped to `[-180, 180]`) at each stop. The engine computes relative turn adjustments automatically from adjacent `PanoramaNode.capture_heading_degrees` values.
- **Lighting Consistency**: Shoot all connected nodes in a single session under consistent ambient lighting (overcast daylight or steady afternoon shade). Avoid sunrise/sunset golden-hour transitions or rapidly passing clouds between adjacent nodes, as sudden exposure/color shifts exaggerate the `FLASH` cut.
- **Source Format**: Export stitched equirectangular images in strict **`2:1` aspect ratio** at **`4K+` (`4096×2048` or `5760×2880`)** `.jpg` (quality 90+) or `.png`.

### 2. Import Pipeline (`tools/import_real_panorama.gd`)
1. Place raw stitched panoramas and a JSON manifest matching `res://tools/sample_manifest.json` into a staging folder outside or inside the repo:
   ```json
   [
     { "file": "street_001.jpg", "lat": 37.774900, "lon": -122.419400, "altitude_m": 12.0, "heading_deg": 0.0 },
     { "file": "street_002.jpg", "lat": 37.774927, "lon": -122.419395, "altitude_m": 12.1, "heading_deg": 12.5 }
   ]
   ```
2. Run the headless importer (validates `2:1` aspect ratio, downsamples to `2048×1024` lossless PNG, writes `.import` flags `compress/mode=0`, `mipmaps/generate=false`, `detect_3d/compress_to=0`, and generates `PanoramaNode` `.tres` resources in `res://assets/textures/real/`):
   ```bash
   godot --headless --path . --script res://tools/import_real_panorama.gd -- /path/to/raw_captures /path/to/manifest.json
   godot --headless --import
   ```
3. Drag the generated `.tres` `PanoramaNode` resources in order into `Main.corridor_nodes` in `res://scenes/main.tscn`.

### 3. Depth Maps for Layered Parallax (`PanoramaNode.depth_map`)
To eliminate uniform-sphere floor glide and produce real near-vs-far parallax across concentric spheres (`NearLayer` `8 m`, `MidLayer` `20 m`, `FarLayer` `40 m`), attach an optional companion depth map to `PanoramaNode.depth_map`:
- **Format**: **16-bit grayscale PNG** (`2:1`, identical pixel dimensions to the panorama — `2048×1024`), lossless (`compress/mode = 0`, `mipmaps/generate = false`, `detect_3d/compress_to = 0`).
- **Encoding**: **Linear depth proximity** (not log): `0` = infinitely far (sky / distant background), `65535` = `0 m` from the capture point.
- **Synthetic test depth maps**: Generated alongside `street_p1..p4.png` (`street_p1_depth.png` .. `street_p4_depth.png`) via `res://scripts/tools/generate_street_corridor.gd`.
- **Real capture depth generation**: Run an external offline monocular depth estimation pass (**Depth Anything v2** or **MiDaS**) on each stitched `2:1` equirectangular capture, normalize linearly (`0` = sky/far, `65535` = `0 m`), save as a matching `2048×1024` 16-bit grayscale PNG, and assign it to `PanoramaNode.depth_map` (do **not** bundle any ML runtime inside Godot). Nodes with `depth_map == null` automatically fall back to `UNIFORM_SPHERE`.
