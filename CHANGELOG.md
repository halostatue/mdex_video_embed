# MDExVideoEmbed Changelog

## 1.1.0 / 2026-12-13

Developed with the assistance of Kiro (auto).

- Updated various dependency versions and added new AI policy and usage rules.

- Added validation of `video-embed` blocks. This is performed on a
  per-provider basis.

  - YouTube video IDs must be 11 to 13 characters of `[A-Za-z0-9_-]`. Unknown
    parameters, a non-integer `start` or `end`, `end` not greater than
    `start`, non-boolean `autoplay`, `mute` or `loop`, invalid `controls` or
    `mode`, and lines without `=` make a block invalid. Blocks that previously
    rendered with these problems now stay as code blocks.

- HTML and Markdown sanitization is performed on `title` and
  `button-aria-label`. Embed query strings are URL-encoded and HTML-escaped.

  - Stop sending `mode` to YouTube in the embed query string.

- Add the `:on_invalid` option for reporting invalid blocks, with
  `MDExVideoEmbed.warn_invalid/1`, `MDExVideoEmbed.raise_invalid/1`, and
  `MDExVideoEmbed.InvalidBlockError`.

## 1.0.1 / 2026-03-04

- Fix a minor bug where MDEx expects unique step names for plugin steps
  attached.

## 1.0.0 / 2026-02-01

- Initial release.
