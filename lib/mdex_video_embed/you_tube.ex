default_consent_message = """
This video is hosted on YouTube. By clicking **Play**, you consent to YouTube setting
cookies and loading external content.
"""

defmodule MDExVideoEmbed.YouTube do
  @moduledoc """
  YouTube video embed provider with privacy-respecting options.

  ## Provider Modes

  YouTube supports two provider modes with different trade-offs:

  | Feature              | Local Mode (`:local`)             | EmbedLite Mode (`:embedlite`)    |
  | -------------------- | --------------------------------- | -------------------------------- |
  | Privacy              | Highest (no contact until click)  | High (delegated to `embedlite`)  |
  | GDPR Compliance      | Built-in consent messaging        | Handled by `embedlite`           |
  | JavaScript Required  | Yes (auto-injected)               | No                               |
  | Custom Consent       | Yes                               | No                               |
  | Initial Page Load    | Thumbnail only                    | Iframe loaded                    |
  | User Interaction     | Two clicks (consent + play)       | One click (play)                 |

  These are selected with `mode: :local` or `mode: :embedlite`, respectively. These may be
  overridden on a case-by-case basis with the embed parameter `mode`.

  > #### Auto-play Behavior {: .info}
  >
  > Local mode may require two clicks when browser auto-play policies block automatic
  > playback. The iframe loads on first click, then user must click play in the YouTube
  > player. EmbedLite mode can auto-play because the iframe is pre-loaded.

  ## Configuration Options

  - `:mode` (default `:local`): Embedding mode (`:local` or `:embedlite`). The
    `:embedlite` embedding mode uses [EmbedLite](https://embedlite.com) iframes.
  - `:consent_message`: Custom consent message for local mode. Treated as a markdown
    fragment with placeholder support.

    The default value is:

    > #{String.replace(default_consent_message, "\n", " ")}

  - `:use_default_css` (default `false`): Inject default CSS styles
  - `:button_text` (default: `"Play {{ title }}"`): Default button text for `:local`
    embedding mode. Treated as a markdown fragment with placeholder support.
  - `:button_aria_label` (default: `"Play video: {{ title }}"`): Default button aria-label
    for `:local` embedding mode. Supports placeholder replacement.

  > #### Markdown Fragment Processing {: .info}
  >
  > The `:consent_message` and `:button_text` options are processed as markdown fragments.
  > **Keep it simple**: use only inline elements like links, emphasis, and strong text.
  > Complex structures (tables, code blocks, nested lists) are not supported and may
  > render incorrectly.

  > #### Placeholder Replacement {: .info}
  >
  > The `:consent_message`, `:button_text`, and `:button_aria_label` options support
  > placeholder replacement. The only supported placeholder value is `title`, written
  > as `{{title}}` or `{{ title }}` (whitespace is ignored).

  ## Asset Dependencies

  ### JavaScript

  No additional JavaScript setup should be required with either embedding mode; `:local`
  embedding automatically injects click-to-load JavaScript functionality and `:embedlite`
  uses direct iframe embedding.

  ### CSS

  The `:local` mode requires CSS for proper display of the thumbnail, overlay, and button.
  You can either:

  1. Set `use_default_css: true` to automatically inject default styles
  2. Provide your own CSS in your stylesheet

  The default CSS is available in `priv/provider/youtube/default.css` and can be used as
  a starting point for custom styling.

  The `:embedlite` mode uses a default iframe and does not require additional CSS.

  ## Block Validation

  Blocks are validated before rendering. The video ID must be 11 to 13 characters from
  `A-Z`, `a-z`, `0-9`, `_` and `-`. Unknown parameters, invalid values, lines without `=`,
  and `end` not greater than `start` make the block invalid. Invalid blocks are left as
  code blocks and reported through the `:on_invalid` option of `MDExVideoEmbed.attach/2`.

  ## Supported Parameters

  All parameters are optional.

  The `title` parameter has HTML tags removed and is HTML-escaped where it is used. When
  substituted into a markdown fragment (`:consent_message`, `:button_text`,
  `button-text`), its punctuation is backslash-escaped so it renders literally.

  ### Mode Override

  - `mode`: Override configured provider mode (`local` or `embedlite`)

  ### Both Modes

  - `title`: Video title for accessibility and display
  - `autoplay` (default `false`): Allow auto-play (true/false)
  - `start`: Start time in seconds
  - `end`: End time in seconds
  - `mute`: Start muted (true/false)
  - `loop`: Loop video (true/false)
  - `controls` (default `show`): Show controls (`show`/`hide` or `1`/`0`)

  ### Local Embedding Mode Only

  - `button-text`: Button text override; treated as a markdown fragment with placeholder
    support.
  - `button-aria-label`: Button aria-label override with placeholder support.
  """

  @behaviour MDExVideoEmbed.Provider

  @default_consent_message default_consent_message
  click_to_load_js = Path.join([__DIR__, "../../priv/provider/youtube/click_to_load.js"])
  default_css_file = Path.join([__DIR__, "../../priv/provider/youtube/default.css"])

  @external_resource click_to_load_js
  @external_resource default_css_file

  @script_body "<script>" <> File.read!(click_to_load_js) <> "</script>"
  @style_body "<style>" <> File.read!(default_css_file) <> "</style>"

  @modes %{"local" => :local, "embedlite" => :embedlite}
  @text_params ~w(title button-text button-aria-label)
  @boolean_params ~w(autoplay mute loop)
  @integer_params ~w(start end)
  @controls_values ~w(show hide 1 0)
  @enum_params ["mode", "controls" | @boolean_params]
  @query_excluded ~w(mode title button-text button-aria-label autoplay)

  @impl MDExVideoEmbed.Provider
  def config(opts) when is_map(opts) do
    mode = Map.get(opts, :mode, Map.get(opts, :provider, :local))
    consent_message = Map.get(opts, :consent_message, @default_consent_message)
    use_default_css = Map.get(opts, :use_default_css, false)
    button_text = Map.get(opts, :button_text, "Play {{ title }}")
    button_aria_label = Map.get(opts, :button_aria_label, "Play video: {{ title }}")

    if mode in [:local, :embedlite] do
      {:ok,
       %{
         mode: mode,
         consent_message: consent_message,
         use_default_css: use_default_css,
         button_text: button_text,
         button_aria_label: button_aria_label
       }}
    else
      {:error, "Invalid YouTube mode #{inspect(mode)} (allowed: [:local, :embedlite])"}
    end
  end

  def config(opts), do: {:error, "Configuration must be a map, got: #{inspect(opts)}"}

  @impl MDExVideoEmbed.Provider
  def embed_html(content, opts) do
    with {:ok, video_id, params} <- MDExVideoEmbed.parse_video_block(content),
         :ok <- validate_video_id(video_id),
         :ok <- validate_params(params),
         :ok <- validate_range(params) do
      mode = Map.get(@modes, Map.get(params, "mode"), Map.get(opts, :mode, :local))
      use_default_css = Map.get(opts, :use_default_css, false)

      case mode do
        :local ->
          {:ok, build_local_embed(video_id, params, opts),
           %{script: true, style: use_default_css}}

        :embedlite ->
          {:ok, build_embedlite_embed(video_id, params), %{style: use_default_css}}
      end
    end
  end

  @impl MDExVideoEmbed.Provider
  def merge_document_flags(existing, new) do
    Map.merge(existing, new, fn
      key, true, _ when key in [:script, :style] -> true
      _key, _, new_val -> new_val
    end)
  end

  @impl MDExVideoEmbed.Provider
  def document_html(flags) do
    Enum.join([render_script(flags), render_style(flags)], "")
  end

  defp build_local_embed(video_id, params, opts) do
    title = normalize_title(params)
    html_title = MDExVideoEmbed.html_escape(title)
    markdown_replacements = %{"title" => MDExVideoEmbed.escape_markdown(title)}

    button_text =
      params
      |> Map.get("button-text", Map.get(opts, :button_text, "Play {{ title }}"))
      |> MDExVideoEmbed.replace_text_params(markdown_replacements)
      |> MDExVideoEmbed.render_markdown_fragment()

    button_aria =
      params
      |> Map.get(
        "button-aria-label",
        Map.get(opts, :button_aria_label, "Play video: {{ title }}")
      )
      |> MDExVideoEmbed.replace_text_params(%{"title" => title})
      |> MDExVideoEmbed.strip_tags()
      |> MDExVideoEmbed.html_escape()

    autoplay = Map.get(params, "autoplay", "false")

    consent_message_html =
      opts
      |> Map.get(:consent_message, @default_consent_message)
      |> MDExVideoEmbed.replace_text_params(markdown_replacements)
      |> MDExVideoEmbed.render_markdown_fragment()

    query_string = build_query_string(params)

    data_params_attr =
      if query_string == "" do
        ""
      else
        ~s( data-video-embed-params="#{MDExVideoEmbed.html_escape(query_string)}")
      end

    data_allow_attr =
      if autoplay == "true" do
        ~s( data-video-embed-allow="true")
      else
        ""
      end

    """
    <div class="video-embed video-embed--youtube" data-video-embed-id="#{video_id}"#{data_params_attr}#{data_allow_attr}>
      <img class="video-embed__thumbnail" id="yt-thumb-#{video_id}"
           src="https://i.ytimg.com/vi/#{video_id}/sddefault.jpg"
           srcset="https://i.ytimg.com/vi/#{video_id}/sddefault.jpg 640w,
                   https://i.ytimg.com/vi/#{video_id}/hqdefault.jpg 480w,
                   https://i.ytimg.com/vi/#{video_id}/mqdefault.jpg 320w,
                   https://i.ytimg.com/vi/#{video_id}/default.jpg 120w"
           sizes="(min-width: 640px) 640px, 100vw"
           alt="#{html_title}"
           loading="lazy">
      <div class="video-embed__overlay">
        <h3 class="video-embed__title">#{html_title}</h3>
        <div class="video-embed__consent">#{consent_message_html}</div>
        <button class="video-embed__show" aria-label="#{button_aria}">
          #{button_text}
        </button>
      </div>
    </div>
    """
  end

  defp build_embedlite_embed(video_id, params) do
    title = params |> normalize_title() |> MDExVideoEmbed.html_escape()
    autoplay = Map.get(params, "autoplay", "false")

    query_string = build_query_string(params)

    query_string =
      if query_string == "" do
        ""
      else
        "?#{MDExVideoEmbed.html_escape(query_string)}"
      end

    allow_parts = ["encrypted-media", "picture-in-picture"]

    allow_parts =
      if autoplay == "true" do
        Enum.concat(allow_parts, ["autoplay"])
      else
        allow_parts
      end

    allow_attr = Enum.join(allow_parts, "; ")

    """
    <div class="video-embed video-embed--embedlite">
      <iframe src="https://embedlite.com/embed/#{video_id}#{query_string}"
              title="#{title}"
              frameborder="0"
              allow="#{allow_attr}"
              referrerpolicy="strict-origin-when-cross-origin"
              allowfullscreen
              loading="lazy">
      </iframe>
    </div>
    """
  end

  defp normalize_title(params) do
    title =
      params
      |> Map.get("title", "")
      |> MDExVideoEmbed.strip_tags()
      |> String.trim()

    if title == "" do
      "YouTube video"
    else
      title
    end
  end

  defp build_query_string(params) do
    params
    |> Map.drop(@query_excluded)
    |> normalize_params()
    |> URI.encode_query()
  end

  defp validate_video_id(video_id) do
    if video_id =~ ~r/\A[A-Za-z0-9_-]{11,13}\z/ do
      :ok
    else
      {:error, {:invalid_video_id, video_id}}
    end
  end

  defp validate_params(params) do
    Enum.find_value(params, :ok, fn {key, value} ->
      case validate_param(key, value) do
        :ok -> nil
        error -> error
      end
    end)
  end

  defp validate_param(key, _value) when key in @text_params, do: :ok
  defp validate_param("mode", value) when is_map_key(@modes, value), do: :ok
  defp validate_param("controls", value) when value in @controls_values, do: :ok

  defp validate_param(key, value) when key in @boolean_params and value in ["true", "false"],
    do: :ok

  defp validate_param(key, value) when key in @integer_params do
    if value =~ ~r/\A\d+\z/ do
      :ok
    else
      {:error, {:invalid_parameter, key, value}}
    end
  end

  defp validate_param(key, value) when key in @enum_params,
    do: {:error, {:invalid_parameter, key, value}}

  defp validate_param(key, _value), do: {:error, {:unknown_parameter, key}}

  defp validate_range(%{"start" => start, "end" => stop}) do
    if String.to_integer(stop) > String.to_integer(start) do
      :ok
    else
      {:error, {:invalid_range, start, stop}}
    end
  end

  defp validate_range(_params), do: :ok

  defp normalize_params(params) do
    Enum.map(params, fn
      {"controls", "show"} -> {"controls", "1"}
      {"controls", "hide"} -> {"controls", "0"}
      {k, v} -> {k, v}
    end)
  end

  defp render_script(%{script: true}), do: @script_body
  defp render_script(_), do: ""

  defp render_style(%{style: true}), do: @style_body
  defp render_style(_), do: ""
end
