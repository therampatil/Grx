# Real Panorama Captures Staging Directory

Place imported real-world equirectangular `.png` textures and generated `PanoramaNode` `.tres` resources here using:

```bash
godot --headless --path . --script res://tools/import_real_panorama.gd -- /path/to/raw_captures /path/to/manifest.json
godot --headless --import
```

See `res://tools/sample_manifest.json` for the expected JSON manifest schema and `res://ASSETS.md` for capture guidelines.
