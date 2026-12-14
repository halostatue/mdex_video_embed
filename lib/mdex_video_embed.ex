defmodule MDExVideoEmbed do
  @moduledoc """
  Privacy-respecting video embed plugin for [MDEx][1].

  [1]: https://hexdocs.pm/mdex/

  Transforms markdown code blocks tagged as `video-embed` into privacy-friendly video
  embeds. Support will be provided only for video services with privacy-respecting embed
  options.

  See the [MDEx plugins guide][2] for more information on using MDEx plugins.

  [2]: https://hexdocs.pm/mdex/plugins.html

  Currently supported services:

  - YouTube (via `youtube-nocookie.com`)

  ## Configuration

  ```elixir
  MDEx.to_html!(markdown,
    plugins: [
      {MDExVideoEmbed, youtube: %{consent_message: "See our [privacy policy](/privacy)"}}
    ]
  )
  ```

  ## Usage Examples

  ### Basic Usage

  Basic video embed with default settings:

  ````elixir
  markdown = \"\"\"
  Check out this video:

  ```video-embed source=youtube
  dQw4w9WgXcQ
  title=Never Gonna Give You Up
  ```
  \"\"\"

  MDEx.to_html!(markdown, plugins: [MDExVideoEmbed])
  ````

  ### Provider-Specific Configuration

  Each provider may support different modes and options. For YouTube:

  ```elixir
  # YouTube with custom consent message
  MDEx.to_html!(markdown,
    plugins: [{MDExVideoEmbed, youtube: %{
      consent_message: "See our [privacy policy](/privacy)"
    }}]
  )

  # YouTube using embedlite.com service
  MDEx.to_html!(markdown,
    plugins: [{MDExVideoEmbed, youtube: %{provider: :embedlite}}]
  )
  ```

  ### Video Parameters

  Control playback behavior with parameters (support varies by provider):

  ````elixir
  markdown = \"\"\"
  ```video-embed source=youtube
  dQw4w9WgXcQ
  title=Rick Astley - Never Gonna Give You Up
  start=30
  end=120
  mute=true
  loop=true
  ```
  \"\"\"

  MDEx.to_html!(markdown, plugins: [MDExVideoEmbed])
  ````

  ## Code Block Syntax

  ````markdown
  ```video-embed source=youtube
  VIDEO_ID
  title=My Video Title
  start=30
  end=120
  ```
  ````

  - First line: `source=PROVIDER` (required)
  - Second line: video ID (required)
  - Subsequent lines: `key=value` parameters (optional)

  ## Configuration Options

  Configuration is provider-specific. Each provider is configured via a map keyed by the
  provider name (e.g., `:youtube`).

  See individual provider modules for their specific configuration options:

  - `MDExVideoEmbed.YouTube`

  ## Supported Parameters

  Parameters are provider-specific. Check individual provider documentation for supported
  parameters.

  ## Output Formats

  The plugin transforms video code blocks into HTML during document processing. This
  affects different MDEx output formats:

  - `to_html!/2` - Produces the intended video embed HTML
  - `to_heex!/2` - HTML blocks pass through to HEEx templates
  - `to_json!/2` - Serializes HTML blocks as `html_block` nodes in the AST
  - `to_xml!/2` - Converts HTML blocks to `<html_block>` XML elements
  - `to_markdown!/2` - Outputs raw HTML (original code block syntax is lost)
  - `to_delta!/2` - May not handle HTML blocks correctly for Quill Delta format

  If you need to preserve the original code block syntax for round-trip markdown
  conversion, don't attach the plugin to the document.

  ## Reporting Invalid Blocks

  A `video-embed` block that cannot be rendered (missing or unknown source, invalid
  video ID, unknown parameter, or invalid parameter value) is left as an ordinary code
  block. By default this happens silently. The `:on_invalid` option sets a callback that
  receives an `t:invalid_block/0` tuple (`{message, details}`) for each such block. The
  callback's return value is ignored. The callback can be provided as a 1-arity function
  or an `t:mfa/0` tuple. The default (`nil`) does nothing.

  Two default callbacks are provided:

  - `warn_invalid/1` logs a warning
  - `raise_invalid/1` raises `MDExVideoEmbed.InvalidBlockError`

  ```elixir
  MDEx.to_html!(markdown,
    plugins: [{MDExVideoEmbed, on_invalid: &MDExVideoEmbed.warn_invalid/1}]
  )

  The MFA form works in config files.
  config :tableau, :config,
    markdown: [
      mdex: [plugins: [{MDExVideoEmbed, on_invalid: {MDExVideoEmbed, :raise_invalid, []}}]]
    ]
  ```

  ## Provider Requirements

  Different providers may have different requirements for JavaScript, CSS, or other
  resources. Check the provider-specific documentation for details.

  See `MDExVideoEmbed.YouTube` for YouTube-specific requirements.

  ## Integration with Tableau

  Example integration with Tableau static site generator:

  ```elixir
  # config/config.exs
  config :tableau, :config,
    markdown: [
      mdex: [
        plugins: [
          {MDExVideoEmbed, youtube: %{consent_message: "View our [privacy policy](/privacy)"}}
        ]
      ]
    ]
  ```

  Or with default settings:

  ```elixir
  config :tableau, :config,
    markdown: [mdex: [plugins: [MDExVideoEmbed]]]
  ```
  """

  alias MDEx.Document
  alias MDExVideoEmbed.InvalidBlockError
  alias MDExVideoEmbed.YouTube

  require Logger

  @providers %{
    "youtube" => YouTube
  }

  @typedoc """
  Details for an invalid `video-embed` block.

  - `:source`: the `source=` value, or `nil` if it could not be determined.
  - `:reason`: a term describing the failure, such as `{:invalid_video_id, id}`,
    `{:unknown_parameter, key}`, or `{:invalid_parameter, key, value}`.
  - `:content`: the raw code block content.
  """
  @type invalid_details :: %{source: String.t() | nil, reason: term(), content: String.t()}

  @typedoc "A human-readable message and the details for an invalid `video-embed` block."
  @type invalid_block :: {String.t(), invalid_details()}

  @typedoc "Callback for invalid `video-embed` blocks. See the module documentation."
  @type on_invalid :: nil | (invalid_block() -> term()) | {module(), atom(), list()}

  @doc """
  Attaches the MDExVideoEmbed plugin into the MDEx document.

  ## Options

  - `:on_invalid` - Callback for blocks that cannot be rendered. See
    [Reporting Invalid Blocks](#module-reporting-invalid-blocks).

  Provider-specific configuration maps keyed by provider name:

  - `:youtube` - YouTube-specific configuration. See `m:MDExVideoEmbed.YouTube`.

  ## Examples

  ```elixir
  MDEx.to_html!(markdown, plugins: [MDExVideoEmbed])

  MDEx.to_html!(markdown,
    plugins: [{MDExVideoEmbed, youtube: %{provider: :embedlite}}]
  )

  MDEx.new(markdown: markdown)
  |> MDExVideoEmbed.attach()
  |> MDEx.to_html!()

  MDEx.new(markdown: markdown)
  |> MDExVideoEmbed.attach(
    youtube: %{
      provider: :local,
      consent_message: "See our [privacy policy](/privacy) before viewing."
    }
  )
  |> MDEx.to_html!()
  ```
  """
  @spec attach(Document.t(), keyword()) :: Document.t()
  def attach(document, options \\ []) do
    {on_invalid, provider_options} = Keyword.pop(options, :on_invalid)
    on_invalid = validate_on_invalid!(on_invalid)

    case validate_provider_options(provider_options) do
      {:ok, validated_options} ->
        document
        |> Document.register_options([:video_embed_options])
        |> Document.put_options(video_embed_options: validated_options)
        |> Document.put_private(:video_embed_on_invalid, on_invalid)
        |> Document.append_steps(video_embed_enable_unsafe: &enable_unsafe/1)
        |> Document.append_steps(video_embed_update_code_blocks: &update_code_blocks/1)
        |> Document.append_steps(video_embed_inject_resources: &inject_resources/1)

      {:error, {provider, reason}} ->
        raise ArgumentError,
              "Invalid configuration for #{provider}: #{inspect(reason)}"
    end
  end

  @doc """
  Logs an invalid `video-embed` block as a warning, for use as an `:on_invalid` callback.
  """
  @spec warn_invalid(invalid_block()) :: :ok
  def warn_invalid({message, _details}), do: Logger.warning(message)

  @doc """
  Raises `MDExVideoEmbed.InvalidBlockError` for an invalid `video-embed` block, for use an
  an `:on_invalid` callback.
  """
  @spec raise_invalid(invalid_block()) :: no_return()
  def raise_invalid({message, details}) do
    raise InvalidBlockError, message: message, details: details
  end

  @doc false
  def replace_text_params(text, params) do
    Enum.reduce(params, text, fn {key, value}, acc ->
      String.replace(acc, ~r/\{\{\s*#{Regex.escape(key)}\s*\}\}/, to_string(value))
    end)
  end

  @doc false
  def render_markdown_fragment(text) do
    text
    |> MDEx.to_html!()
    |> String.trim()
  end

  # Escapes text for use in HTML element content or quoted attribute values.
  @doc false
  def html_escape(text) do
    String.replace(text, ["&", "<", ">", "\"", "'"], fn
      "&" -> "&amp;"
      "<" -> "&lt;"
      ">" -> "&gt;"
      "\"" -> "&quot;"
      "'" -> "&#39;"
    end)
  end

  # Removes anything that looks like an HTML tag.
  @doc false
  def strip_tags(text), do: String.replace(text, ~r/<[^>]*>/, "")

  # Backslash-escapes ASCII punctuation so that text is literal when substituted into
  # a markdown fragment.
  @doc false
  def escape_markdown(text), do: String.replace(text, ~r/[!-\/:-@\[-`{-~]/, &("\\" <> &1))

  # Parses a video code block into a `{video_id, map()}` result.
  #
  # This is a helper function for internal providers. The first non-empty line becomes the
  # video ID value, and subsequent key=value lines are parsed into the map.
  #
  # Keys and values are trimmed. A line without `=` is an error.
  #
  # Examples:
  #
  #   parse_video_block("""
  #   dQw4w9WgXcQ
  #   title=Test Video
  #   start=30
  #   """)
  #   #=> {:ok, "dQw4w9WgXcQ", %{"title" => "Test Video", "start" => "30"}}
  #
  #   parse_video_block("")
  #   #=> {:error, :empty_block}
  #
  #   parse_video_block("dQw4w9WgXcQ\nstart")
  #   #=> {:error, {:invalid_line, "start"}}
  @doc false
  def parse_video_block(content) do
    lines =
      content
      |> String.split("\n")
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    case lines do
      [] ->
        {:error, :empty_block}

      [video | rest] ->
        case parse_rest_kv(rest) do
          {:ok, params} -> {:ok, video, params}
          error -> error
        end
    end
  end

  defp validate_on_invalid!(nil), do: nil
  defp validate_on_invalid!(fun) when is_function(fun, 1), do: fun

  defp validate_on_invalid!({module, function, args} = mfa)
       when is_atom(module) and is_atom(function) and is_list(args) do
    if Code.ensure_loaded?(module) and function_exported?(module, function, length(args) + 1) do
      mfa
    else
      raise ArgumentError,
            "Invalid :on_invalid option: #{inspect(module)}.#{function}/#{length(args) + 1} is not exported"
    end
  end

  defp validate_on_invalid!(other) do
    raise ArgumentError,
          "Invalid :on_invalid option: expected nil, a 1-arity function, or {module, function, args}, " <>
            "got: #{inspect(other)}"
  end

  defp validate_provider_options(options) do
    Enum.reduce_while(options, {:ok, %{}}, &validate_provider_options/2)
  end

  defp validate_provider_options({provider, opts}, {:ok, acc}) do
    provider = to_string(provider)

    case validate_provider_option(provider, opts) do
      {:ok, opts} -> {:cont, {:ok, Map.put(acc, provider, opts)}}
      :skip -> {:cont, {:ok, acc}}
      {:error, reason} -> {:halt, {:error, {provider, reason}}}
    end
  end

  defp validate_provider_option(provider, opts) do
    case get_provider_module(provider) do
      {:ok, provider_module} -> provider_module.config(opts)
      _ -> :skip
    end
  end

  defp enable_unsafe(document) do
    Document.put_render_options(document, unsafe: true)
  end

  defp update_code_blocks(document) do
    options = Document.get_option(document, :video_embed_options) || []
    on_invalid = Document.get_private(document, :video_embed_on_invalid)

    {document, document_flags} =
      MDEx.traverse_and_update(document, %{}, fn
        %MDEx.CodeBlock{info: "video-embed", literal: content} = node, flags ->
          report_invalid(on_invalid, nil, :missing_source, content)
          {node, flags}

        %MDEx.CodeBlock{info: "video-embed " <> info, literal: content} = node, flags ->
          transform_video_block(node, info, content, options, on_invalid, flags)

        node, flags ->
          {node, flags}
      end)

    Document.put_private(document, :video_embed_flags, document_flags)
  end

  defp inject_resources(document) do
    document_flags = Document.get_private(document, :video_embed_flags, %{})

    Enum.reduce(document_flags, document, fn {provider_module, flags}, doc ->
      html = provider_module.document_html(flags)

      if html == "" do
        doc
      else
        Document.put_node_in_document_root(doc, %MDEx.HtmlBlock{literal: html}, :top)
      end
    end)
  end

  defp transform_video_block(node, info, content, options, on_invalid, flags) do
    case parse_source(info) do
      {:ok, source} ->
        transform_source_block(node, source, content, options, on_invalid, flags)

      {:error, reason} ->
        report_invalid(on_invalid, nil, reason, content)
        {node, flags}
    end
  end

  defp transform_source_block(node, source, content, options, on_invalid, flags) do
    with {:ok, provider_module} <- fetch_provider(source),
         provider_opts = get_provider_options(options, source),
         {:ok, html, provider_flags} <- provider_module.embed_html(content, provider_opts) do
      updated_flags = merge_provider_flags(flags, provider_module, provider_flags)
      {%MDEx.HtmlBlock{literal: html, nodes: node.nodes}, updated_flags}
    else
      {:error, reason} ->
        report_invalid(on_invalid, source, reason, content)
        {node, flags}
    end
  end

  defp parse_source(info) do
    case String.split(info, "=", parts: 2, trim: true) do
      ["source", source] -> {:ok, source}
      _ -> {:error, {:invalid_source, info}}
    end
  end

  defp fetch_provider(source) do
    case get_provider_module(source) do
      {:ok, provider_module} -> {:ok, provider_module}
      :error -> {:error, {:unknown_source, source}}
    end
  end

  defp get_provider_module(source), do: Map.fetch(@providers, source)

  defp report_invalid(nil, _source, _reason, _content), do: :ok

  defp report_invalid(on_invalid, source, reason, content) do
    details = %{source: source, reason: reason, content: content}

    prefix =
      if source do
        "Invalid video-embed block (source=#{source})"
      else
        "Invalid video-embed block"
      end

    event = {prefix <> ": " <> describe_invalid(reason), details}

    case on_invalid do
      fun when is_function(fun, 1) -> fun.(event)
      {module, function, args} -> apply(module, function, [event | args])
    end

    :ok
  end

  defp describe_invalid(:missing_source), do: "missing source=PROVIDER"

  defp describe_invalid({:invalid_source, info}),
    do: "expected source=PROVIDER, got #{inspect(info)}"

  defp describe_invalid({:unknown_source, source}), do: "unknown source #{inspect(source)}"
  defp describe_invalid(:empty_block), do: "missing video ID"
  defp describe_invalid({:invalid_line, line}), do: "expected key=value, got #{inspect(line)}"
  defp describe_invalid({:invalid_video_id, id}), do: "invalid video ID #{inspect(id)}"
  defp describe_invalid({:unknown_parameter, key}), do: "unknown parameter #{inspect(key)}"

  defp describe_invalid({:invalid_parameter, key, value}),
    do: "invalid value #{inspect(value)} for parameter #{inspect(key)}"

  defp describe_invalid({:invalid_range, start, stop}),
    do: "end (#{stop}) must be greater than start (#{start})"

  defp describe_invalid(reason), do: inspect(reason)

  defp get_provider_options(options, source), do: Map.get(options, source) || %{}

  # coveralls-ignore-next-line
  defp merge_provider_flags(flags, _provider_module, nil), do: flags

  defp merge_provider_flags(flags, provider_module, provider_flags) do
    Map.update(flags, provider_module, provider_flags, fn existing ->
      provider_module.merge_document_flags(existing, provider_flags)
    end)
  end

  defp parse_rest_kv(lines) do
    Enum.reduce_while(lines, {:ok, %{}}, fn line, {:ok, acc} ->
      case String.split(line, "=", parts: 2) do
        [key, value] when key != "" ->
          {:cont, {:ok, Map.put(acc, String.trim(key), String.trim(value))}}

        _ ->
          {:halt, {:error, {:invalid_line, line}}}
      end
    end)
  end
end
