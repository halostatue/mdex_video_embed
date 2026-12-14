# MDExVideoEmbed Usage Rules

MDExVideoEmbed is an [MDEx](https://hexdocs.pm/mdex/) plugin that turns fenced
code blocks into privacy-respecting video embeds. Only providers with
privacy-enhanced embed options are supported. Currently that is YouTube only.

## Enabling the Plugin

Pass it in `plugins:`. Configuration is a keyword list of provider-name keys,
each with a **map** of options (not a keyword list).

```elixir
MDEx.to_html!(markdown, plugins: [MDExVideoEmbed])

MDEx.to_html!(markdown,
  plugins: [{MDExVideoEmbed, youtube: %{mode: :embedlite}}]
)

MDEx.new(markdown: markdown)
|> MDExVideoEmbed.attach(youtube: %{use_default_css: true})
|> MDEx.to_html!()
```

- Invalid provider configuration raises `ArgumentError` from `attach/2`.
- Provider keys that are not known providers are silently ignored.
- The plugin sets MDEx's `render: [unsafe: true]` so the generated HTML is not
  stripped. This affects the whole document, including any raw HTML in the
  source markdown. Embed parameters are validated and escaped, but other raw
  HTML is not. Do not run it on untrusted markdown without sanitizing the
  output.

## Code Block Syntax

The info string must start with `video-embed` followed by `source=PROVIDER`.
The first line of the body is the video ID. Later lines are `key=value`
parameters.

````markdown
```video-embed source=youtube
dQw4w9WgXcQ
title=Never Gonna Give You Up
start=30
end=120
```
````

- The info string is `video-embed source=...`, not `video source=...`. Blocks
  that do not match are left as ordinary code blocks.
- Invalid blocks are also left as ordinary code blocks. A block is invalid if
  it has a missing or unknown `source`, an empty body, an invalid video ID, an
  unknown parameter, an invalid parameter value, or a body line without `=`.
- Parameter values are not quoted. Everything after the first `=` is the
  value, and keys and values are trimmed.

## Reporting Invalid Blocks

Invalid blocks are silent by default. Set `:on_invalid` to see them:

```elixir
# Log a warning per invalid block
{MDExVideoEmbed, on_invalid: &MDExVideoEmbed.warn_invalid/1}

# Fail the build (MFA form works in config files)
{MDExVideoEmbed, on_invalid: {MDExVideoEmbed, :raise_invalid, []}}
```

`:on_invalid` accepts `nil`, a 1-arity function, or `{module, function, args}`
(called as `apply(module, function, [invalid_block | args])`). The callback
receives `{message, %{source: source, reason: reason, content: content}}`.
`raise_invalid/1` raises `MDExVideoEmbed.InvalidBlockError`. Prefer
`raise_invalid/1` in CI or static-site builds so that typos are not shipped as
code blocks.

## YouTube

Configuration map keys (all optional):

- `:mode` (`:local` or `:embedlite`, default `:local`). `:provider` is
  accepted as an alias.
- `:consent_message`: markdown fragment (local mode only).
- `:button_text`, default `"Play {{ title }}"`: markdown fragment (local mode
  only).
- `:button_aria_label`, default `"Play video: {{ title }}"` (local mode only).
- `:use_default_css`, default `false`.

`:consent_message`, `:button_text` and `:button_aria_label` accept only the
`{{title}}` placeholder. Keep the markdown fragments to inline elements
(links, emphasis). Block structures render incorrectly.

Block parameters (all optional): `title`, `autoplay`, `start`, `end`, `mute`,
`loop`, `controls` (`show`/`hide`/`1`/`0`), and `mode` to override the
configured mode per block. In local mode only, `button-text` and
`button-aria-label` override the configured values. Note the hyphens in the
block parameter names versus the underscores in the configuration keys.

Validation rules:

- The video ID is 11 to 13 characters of `A-Z`, `a-z`, `0-9`, `_` and `-`.
- `start` and `end` are non-negative integers (seconds, not `1:30`). If both
  are given, `end` must be greater than `start`.
- `autoplay`, `mute` and `loop` are `true` or `false`.
- `mode` is `local` or `embedlite`.

`title` has HTML tags removed and is HTML-escaped. When it is substituted into
a markdown fragment, its markdown is rendered literally. Do not put markup in
titles.

### Choosing a Mode

- `:local` (default): no request to YouTube until the viewer clicks. Shows a
  thumbnail and consent message, and injects a small click-to-load script. May
  need a second click because of browser auto-play policy.
- `:embedlite`: loads an [EmbedLite](https://embedlite.com) `iframe`
  immediately. One click to play, no script injected, no custom consent
  message.

### CSS

Local mode needs CSS for the thumbnail, overlay, and button. Either set
`use_default_css: true` (injects a `<style>` block) or supply your own styles
for the `video-embed*` classes. The default stylesheet is
`priv/provider/youtube/default.css`. EmbedLite mode needs no CSS.

The script and style are injected once per document, at the top, regardless of
how many video blocks it contains.

## Output Formats

The plugin rewrites blocks into HTML nodes. `to_html!/2` and `to_heex!/2` give
the intended result. `to_markdown!/2` emits the raw HTML and loses the
original block syntax. To round-trip markdown, do not attach the plugin.

## Adding a Provider

Implement the `MDExVideoEmbed.Provider` behaviour (`config/1`, `embed_html/2`,
`merge_document_flags/2`, `document_html/1`) and register the module in the
`@providers` map in `MDExVideoEmbed`. Do not add providers that lack a
privacy-enhanced embed option.
