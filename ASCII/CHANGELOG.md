# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [2.0.0] - 2026-08-06

### Added

- High Resolution Glyphs toggle (`_BASCII_HighRes`) that renders glyphs on a 5x7 grid instead of 3x5.
- Saturation (`_BASCII_Saturation`) and Hue Shift (`_BASCII_HueShift`) color grading controls.
- Solid `_BASCII_BackgroundColor` property to define the background color independently of the sampled texture.
- `_BASCII_Spacing` as its own vector property for cell spacing, split out of the old grid size vector.
- Hidden `_BASCII_Version` property for future upgrade detection.
- Inspector grouping via `[Header(Grid)]`, `[Header(Tone)]`, `[Header(Color)]`.

### Changed

- All shader properties renamed with a `_BASCII_` prefix (e.g. `_GridSize` -> `_BASCII_GridSize`, `_TintColor` -> `_BASCII_TintColor`) to avoid collisions with other shaders.
- `Use Solid Ink Color` now defaults to on, and `Ink Color` now defaults to white instead of green.
- Background Dim now blends between `_BASCII_BackgroundColor` and the sampled texture color instead of only darkening it, and its default changed from 0.15 to 0.5.
- Ink color tint now respects the tint color's alpha, fading back to the sampled texture color.
- Grid layout and glyph aspect ratio are now computed once per vertex instead of per pixel.
- Cell sampling now selects a mip level matching the grid cell footprint, reducing shimmering on detailed textures (previously always sampled mip 0).

### Removed

- `_GlyphResolution` property; glyph pixel dimensions are now fixed internally based on the High Resolution Glyphs toggle.

### Fixed

- Corrected the `:` and `#` glyph bitmaps, which previously used the wrong bit positions/values.
- Fixed a potential out-of-bounds bit shift in the glyph sampling function when the cell UV rounded up to `1.0`.

## [1.0.0] - 2026-08-05

- Initial release of the ASCII project.
