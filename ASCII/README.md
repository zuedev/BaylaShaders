<img src="preview.png" height="250px" />

# Bayla's ASCII Art Shader (`bayla/ASCII`)

A lightweight Unity unlit and post-processing shader that transforms textures into retro ASCII art using bitmask-driven procedural glyphs.

## Properties Reference

| Property                  | Display Name             | Type          | Default            | Description                                                                                                              |
| :------------------------ | :----------------------- | :------------ | :----------------- | :----------------------------------------------------------------------------------------------------------------------- |
| `_MainTex`                | Texture                  | 2D            | `white`            | Primary source texture for color and luminance sampling.                                                                 |
| `_BASCII_GridSize`        | Grid Resolution          | Vector        | `(100, 100, 0, 0)` | `(X, Y)` defines the number of columns and rows in the cell grid.                                                        |
| `_BASCII_Spacing`         | Cell Spacing Multiplier  | Vector        | `(1, 1, 0, 0)`     | `(X, Y)` multiplies grid density; either component `<= 0` falls back to `(1, 1)`.                                        |
| `_BASCII_HighRes`         | High Resolution Glyphs   | Toggle        | `0`                | Switches glyphs from a 3x5 bitmask (`0`) to a 5x7 bitmask (`1`) for finer detail.                                        |
| `_BASCII_Brightness`      | Brightness Multiplier    | Range(0, 5)   | `1.0`              | Multiplies input luminance prior to glyph threshold selection.                                                           |
| `_BASCII_Contrast`        | Contrast Multiplier      | Range(0, 5)   | `1.0`              | Adjusts character mapping contrast relative to midtone luminance.                                                        |
| `_BASCII_Invert`          | Invert Luminance Mapping | Toggle        | `0`                | Inverts glyph ordering (maps high luminance to low-density characters).                                                  |
| `_BASCII_Saturation`      | Saturation               | Range(-1, 5)  | `1.0`              | `0` = grayscale, `1` = unchanged, negative values flip saturated colors to their complement.                             |
| `_BASCII_HueShift`        | Hue Shift                | Range(0, 360) | `0.0`              | Rotates the sampled color's hue in degrees before glyph selection.                                                       |
| `_BASCII_UseTint`         | Use Solid Ink Color      | Toggle        | `1`                | Toggles between sampled texture colors (`0`) and uniform ink color (`1`).                                                |
| `_BASCII_TintColor`       | Ink Color                | Color         | `(1, 1, 1, 1)`     | Foreground color used for glyph pixels when `_BASCII_UseTint` is enabled; alpha fades back to the sampled texture color. |
| `_BASCII_BackgroundColor` | Background Color         | Color         | `(0, 0, 0, 1)`     | Color used for background pixels inside character cells.                                                                 |
| `_BASCII_BackgroundDim`   | Background Dim           | Range(0, 1)   | `0.5`              | Blends between `_BASCII_BackgroundColor` (`0`) and the full sampled texture color (`1`).                                 |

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

- **Built-in RP**: Use `Graphics.Blit` inside an `OnRenderImage` mono script.
- **URP**: Pass the shader to a custom Scriptable Render Feature using a Blit render pass.

## Support

If you encounter issues or need help setting up the shader, reach out through either of the following channels:

- **Discord:** https://discord.com/invite/2P7KjsxDhK
- **Email:** `svalbayla@gmail.com`
