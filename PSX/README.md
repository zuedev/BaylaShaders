<img src="previews/preview_far_top.gif.png" height="250px" />

# Bayla's PSX Shader (`bayla/PSX`)

A plug-and-play Unity unlit shader that transforms textures into retro PlayStation 1-style graphics using a combination of dithering, color quantization, and pixelation.

## Properties Reference

| Property                      | Display Name                    | Type            | Default            | Description                                                                                                         |
| :---------------------------- | :------------------------------ | :-------------- | :----------------- | :------------------------------------------------------------------------------------------------------------------ |
| `_MainTex`                    | Texture                         | 2D              | `white`            | Primary source texture.                                                                                             |
| `_BPSX_Color`                 | Tint                            | Color           | `(1, 1, 1, 1)`     | Multiplied into the sampled color, before or after grading depending on `_BPSX_ColorGradeTint`.                     |
| `_BPSX_EnableVertexColor`     | Use Vertex Colors               | Toggle          | `0`                | Multiplies the final albedo by the mesh's vertex colors (defaults to white if the mesh has none).                   |
| `_BPSX_Saturation`            | Saturation                      | Range(-1, 5)    | `1.0`              | `0` = grayscale, `1` = unchanged, negative values flip saturated colors to their complement.                        |
| `_BPSX_Contrast`              | Contrast                        | Range(-1, 5)    | `1.0`              | Pivots color around mid-gray.                                                                                       |
| `_BPSX_HueShift`              | Hue Shift                       | Range(0, 360)   | `0.0`              | Rotates the sampled color's hue in degrees.                                                                         |
| `_BPSX_ColorGradeTint`        | Apply To Tint                   | Toggle          | `0`                | `0` = grade the sampled texture then multiply by Tint; `1` = grade the already-tinted result.                       |
| `_BPSX_EnableVertexSnap`      | Enable Vertex Snap              | Toggle          | `1`                | Snaps clip-space vertex positions to a virtual screen grid, recreating PS1-style geometry jitter.                   |
| `_BPSX_SnapResolution`        | Snap Resolution                 | Vector          | `(320, 240, 0, 0)` | `(X, Y)` virtual screen size in pixels used by vertex snapping.                                                     |
| `_BPSX_EnableAffine`          | Enable Affine Texture Warp      | Toggle          | `1`                | Uses linear (non-perspective-correct) UV interpolation for authentic texture warping.                               |
| `_BPSX_EnableCustomFiltering` | Enable Custom Texture Filtering | Toggle          | `1`                | Overrides the texture's import Filter Mode with `_BPSX_FilterMode` instead of the sampler's own setting.            |
| `_BPSX_FilterMode`            | Texture Filter Mode             | Enum            | `Point (0)`        | `Point` (authentic PS1 look) or `Bilinear`, manually reconstructed at mip 0 (no mipmaps, for distance shimmer).     |
| `_BPSX_EnablePixelation`      | Enable Texture Pixelation       | Toggle          | `1`                | Quantizes UVs so the texture reads as chunky low-res texels.                                                        |
| `_BPSX_PixelDensity`          | Texture Pixelation (texels)     | Range(8, 256)   | `64`               | Number of texels per unit UV space when pixelation is enabled.                                                      |
| `_BPSX_EnablePosterize`       | Enable Posterization            | Toggle          | `1`                | Rounds each color channel to a limited number of levels.                                                            |
| `_BPSX_ColorLevels`           | Posterize Color Levels          | Range(4, 64)    | `32`               | Number of levels per channel; `32` matches the PS1's 15-bit color output.                                           |
| `_BPSX_EnableDither`          | Enable PS1 Dithering            | Toggle          | `1`                | Applies the PS1's hardware 4x4 ordered dither pattern before quantization; only takes effect with posterization on. |
| `_BPSX_EnableScanlines`       | Enable Scanlines                | Toggle          | `1`                | Overlays screen-space CRT scanlines.                                                                                |
| `_BPSX_ScanlineCount`         | Scanline Count                  | Range(50, 1000) | `240`              | Number of scanlines across the screen height.                                                                       |
| `_BPSX_ScanlineIntensity`     | Scanline Intensity              | Range(0, 1)     | `0.5`              | Blends between no scanlines (`0`) and full-strength scanlines (`1`).                                                |
| `_BPSX_EnableGouraud`         | Per-Vertex (Gouraud) Lighting   | Toggle          | `1`                | `1` = authentic per-vertex lighting; `0` = smoother per-pixel lighting.                                             |

## Usage Guide

### Surface / UI Material

1. Create a standard Material and set its shader to `bayla/PSX`.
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
