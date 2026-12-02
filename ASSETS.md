# Panorama Assets Guide

## Where to Place Real Equirectangular Panoramas
Drop your final equirectangular panorama texture into:

```
res://assets/textures/
```

Currently, the main scene (`res://scenes/main.tscn`) points its `WorldEnvironment` → `Environment` → `Sky` → `PanoramaSkyMaterial` → `panorama` property at:

```
res://assets/textures/test_panorama.png
```

To swap in a real panorama without changing scene wiring, either:
1. Replace `res://assets/textures/test_panorama.png` directly (for `.png`), **or**
2. Place your `.jpg` / `.hdr` / `.exr` file in `res://assets/textures/` (for example `res://assets/textures/scene_01_panorama.hdr`) and assign it to `WorldEnvironment`'s `Environment → Sky → PanoramaSkyMaterial → panorama` in `scenes/main.tscn`.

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
```

### Expected Format, Frame Size & Pivot

| Property | Requirement |
| --- | --- |
| **Intended Frame Size** | `32×48` px (or matching integer multiple scaled via `pixel_size` to ~50–70 px tall at default `FOV = 75°`) |
| **Pivot** | **Bottom-center** (feet flush on the bottom row `y = height - 1`; `Sprite3D.offset = Vector2(0, height / 2)` with `centered = true`) |
| **Format** | Transparent `PNG` (`RGBA8`) with crisp pixel edges and a 1px dark outline |
| **Texture Filter** | `Sprite3D.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST` (no mipmaps, no anisotropic filtering) |
| **Import Settings** | `compress/mode = Lossless` (`0`), `mipmaps/generate = false` |

### Replacing the Placeholder
1. Replace `res://assets/sprites/character_idle.png` in-place with a `32×48` bottom-center aligned transparent PNG, keeping `Lossless` compression and `mipmaps/generate = false` in the `.import` settings, **or**
2. Place a new PNG in `res://assets/sprites/` and assign it to `SubViewport/CharacterSprite`'s `texture` in `res://scenes/main.tscn` (updating `base_offset_texels.y` to `frame_height / 2.0` if frame height changes).
3. Regenerate the placeholder character sprite at any time with:

```bash
godot --headless --path . --script res://scripts/tools/generate_character_sprite.gd
```
