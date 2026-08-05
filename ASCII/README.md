<img src="1.png" height="100px"/>

# ASCII Art Shader (`bayla/ASCII`)

A lightweight Unity unlit and post-processing shader that transforms textures into retro ASCII art using bitmask-driven procedural glyphs.

## Features

* **Procedural Glyph Generation**: Draws characters directly via uint bitmasks without requiring external font textures or glyph atlases.
* **Custom Ink & Palette**: Option to retain original texture colors per character cell or apply a solid ink tint (such as classic CRT green).
* **Dynamic Luminance Mapping**: Built-in brightness, contrast, background dimming, and inversion controls for tweaking character density thresholds.
* **Aspect Correction**: Grid scaling automatically accounts for main texture aspect ratios and custom cell spacing.
* **VR & Instancing Ready**: Built with Unity single-pass stereo and instancing support macros.

## Properties Reference

| Property | Display Name | Type | Default | Description |
| :--- | :--- | :--- | :--- | :--- |
| `_MainTex` | Texture | 2D | `white` | Primary source texture for color and luminance sampling. |
| `_GridSize` | GridResolution | Vector | `(128, 128, 0, 0)` | `(X, Y)` defines cell grid dimensions. `(Z, W)` controls spacing multipliers if greater than zero. |
| `_Brightness` | Sensitivity / Brightness | Range(0, 5) | `1.0` | Multiplies input luminance prior to glyph threshold selection. |
| `_Contrast` | Contrast Multiplier | Range(0, 5) | `1.0` | Adjusts character mapping contrast relative to midtone luminance. |
| `_BackgroundDim` | Background Dim | Range(0, 1) | `0.15` | Multiplier for background pixel brightness inside character cells. |
| `_UseTint` | Use Solid Ink Color | Toggle | `0` | Toggles between sampled texture colors (`0`) and uniform ink color (`1`). |
| `_TintColor` | Ink Color | Color | `(0, 1, 0, 1)` | Foreground color used for glyph pixels when `_UseTint` is enabled. |
| `_Invert` | Invert Luminance Mapping | Toggle | `0` | Inverts glyph ordering (maps high luminance to low-density characters). |
| `_GlyphResolution` | Glyph Pixel Resolution | Vector | `(4, 6, 0, 0)` | Internal grid resolution inside each individual character cell. |

## Character Ramp

The shader calculates cell luminance and maps it to seven procedural bitmask levels:

1. **Space** (` `): Empty background.
2. **Dot** (`.`): Low density mark.
3. **Colon** (`:`): Vertical twin dots.
4. **Dash** (`-`): Mid-height horizontal line.
5. **Plus** (`+`): Cross pattern.
6. **Hash** (`#`): High density grid.
7. **Block** (`█`): Full pixel block fill.

## Usage Guide

### Surface / UI Material
1. Create a standard Material and set its shader to `bayla/ASCII`.
2. Assign a texture to `_MainTex`.
3. Apply the material to a 3D Mesh or UI Canvas target.

### Post-Processing Effect
To apply this shader as a full-screen camera effect:
* **Built-in RP**: Use `Graphics.Blit` inside an `OnRenderImage` mono script.
* **URP**: Pass the shader to a custom Scriptable Render Feature using a Blit render pass.
