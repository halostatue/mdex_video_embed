defmodule MDExVideoEmbed.YouTubeTest do
  use ExUnit.Case, async: true

  describe "config/1" do
    test "accepts :local provider" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{mode: :local})
      assert config.mode == :local
    end

    test "accepts :embedlite provider" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{mode: :embedlite})
      assert config.mode == :embedlite
    end

    test "defaults to :local provider" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{})
      assert config.mode == :local
    end

    test "defaults use_default_css to false" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{})
      assert config.use_default_css == false
    end

    test "accepts use_default_css option" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{use_default_css: true})
      assert config.use_default_css == true
    end

    test "accepts custom consent_message" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{consent_message: "Custom"})
      assert config.consent_message == "Custom"
    end

    test "accepts custom button_text" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{button_text: "Watch Now"})
      assert config.button_text == "Watch Now"
    end

    test "accepts custom button_aria_label" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{button_aria_label: "Start video"})
      assert config.button_aria_label == "Start video"
    end

    test "defaults button_text to 'Play {{ title }}'" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{})
      assert config.button_text == "Play {{ title }}"
    end

    test "defaults button_aria_label to 'Play video: {{ title }}'" do
      assert {:ok, config} = MDExVideoEmbed.YouTube.config(%{})
      assert config.button_aria_label == "Play video: {{ title }}"
    end

    test "rejects invalid provider mode" do
      assert {:error, reason} = MDExVideoEmbed.YouTube.config(%{mode: :invalid})
      assert is_binary(reason)
    end

    test "rejects invalid config type" do
      assert {:error, reason} = MDExVideoEmbed.YouTube.config("not a map")
      assert is_binary(reason)
    end
  end

  describe "local mode rendering" do
    test "generates placeholder with thumbnail and button" do
      assert {:ok, html} = to_html("```video-embed source=youtube\ndQw4w9WgXcQ\n```")

      assert html =~ "video-embed--youtube"
      assert html =~ "video-embed__thumbnail"
      assert html =~ "video-embed__show"
      assert html =~ "Play"
      refute html =~ "<iframe"
    end

    test "includes consent message" do
      assert {:ok, html} = to_html("```video-embed source=youtube\ndQw4w9WgXcQ\n```")

      assert html =~ "video-embed__consent"
      assert html =~ "video-embed__overlay"
    end

    test "renders custom consent message as markdown" do
      assert {:ok, html} =
               to_html(
                 "```video-embed source=youtube\ndQw4w9WgXcQ\n```",
                 youtube: %{consent_message: "See [privacy](/privacy)."}
               )

      assert html =~ ~s(<a href="/privacy">privacy</a>)
    end

    test "supports {{ title }} placeholder in consent message" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 title=My Video
                 ```
                 """,
                 youtube: %{consent_message: "Watch **{{ title }}** on YouTube."}
               )

      assert html =~ "Watch <strong>My Video</strong> on YouTube."
    end

    test "uses title in alt text and aria-label" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               title=Test Video
               ```
               """)

      assert html =~ ~s(alt="Test Video")
      assert html =~ ~s(aria-label="Play video: Test Video")
    end

    test "defaults to 'YouTube video' when title missing" do
      assert {:ok, html} = to_html("```video-embed source=youtube\ndQw4w9WgXcQ\n```")

      assert html =~ ~s(alt="YouTube video")
      assert html =~ ~s(aria-label="Play video: YouTube video")
    end

    test "defaults to 'YouTube video' when title blank" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               title=
               ```
               """)

      assert html =~ ~s(alt="YouTube video")
      assert html =~ ~s(aria-label="Play video: YouTube video")
    end

    test "includes thumbnail with srcset" do
      assert {:ok, html} = to_html("```video-embed source=youtube\ndQw4w9WgXcQ\n```")

      assert html =~ "i.ytimg.com/vi/dQw4w9WgXcQ/sddefault.jpg 640w"
      assert html =~ "i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg 480w"
      assert html =~ "i.ytimg.com/vi/dQw4w9WgXcQ/mqdefault.jpg 320w"
      assert html =~ "i.ytimg.com/vi/dQw4w9WgXcQ/default.jpg 120w"
      assert html =~ ~s(loading="lazy")
    end

    test "stores parameters in data-video-embed-params" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               start=30
               end=60
               ```
               """)

      assert html =~ "start=30"
      assert html =~ "end=60"
      assert html =~ "data-video-embed-params="
    end

    test "excludes title from data-video-embed-params" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               title=Test
               start=30
               ```
               """)

      assert html =~ "start=30"
      refute html =~ ~r/data-video-embed-params="[^"]*title/
    end

    test "excludes autoplay from data-video-embed-params" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               autoplay=true
               start=30
               ```
               """)

      assert html =~ "start=30"
      refute html =~ ~r/data-video-embed-params="[^"]*autoplay/
    end

    test "excludes button-text from data-video-embed-params" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               button-text=Click Me
               start=30
               ```
               """)

      assert html =~ "start=30"
      refute html =~ ~r/data-video-embed-params="[^"]*button-text/
    end

    test "excludes button-aria-label from data-video-embed-params" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               button-aria-label=Custom Label
               start=30
               ```
               """)

      assert html =~ "start=30"
      refute html =~ ~r/data-video-embed-params="[^"]*button-aria-label/
    end

    test "adds data-video-embed-allow when autoplay=true" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               autoplay=true
               ```
               """)

      assert html =~ ~s(data-video-embed-allow="true")
    end

    test "omits data-video-embed-allow when autoplay=false" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               autoplay=false
               ```
               """)

      refute html =~ "data-video-embed-allow"
    end

    test "converts controls=hide to controls=0" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               controls=hide
               ```
               """)

      assert html =~ "controls=0"
    end

    test "converts controls=show to controls=1" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               controls=show
               ```
               """)

      assert html =~ "controls=1"
    end

    test "preserves numeric controls values" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               controls=0
               ```
               """)

      assert html =~ "controls=0"
    end

    test "injects script by default" do
      assert {:ok, html} = to_html("```video-embed source=youtube\ndQw4w9WgXcQ\n```")

      assert html =~ "<script>"
      assert html =~ "video-embed__show"
    end

    test "injects CSS when use_default_css is true" do
      assert {:ok, html} =
               to_html(
                 "```video-embed source=youtube\ndQw4w9WgXcQ\n```",
                 youtube: %{use_default_css: true}
               )

      assert html =~ "<style>"
      assert html =~ ".video-embed"
    end

    test "does not inject CSS when use_default_css is false" do
      assert {:ok, html} = to_html("```video-embed source=youtube\ndQw4w9WgXcQ\n```")

      refute html =~ "<style>"
    end
  end

  describe "embedlite mode rendering" do
    test "generates iframe embed" do
      assert {:ok, html} =
               to_html(
                 "```video-embed source=youtube\ndQw4w9WgXcQ\n```",
                 youtube: %{mode: :embedlite}
               )

      assert html =~ "video-embed--embedlite"
      assert html =~ "<iframe"
      assert html =~ "embedlite.com/embed/dQw4w9WgXcQ"
      refute html =~ "video-embed__thumbnail"
      refute html =~ "video-embed__consent"
    end

    test "includes required allow attributes" do
      assert {:ok, html} =
               to_html(
                 "```video-embed source=youtube\ndQw4w9WgXcQ\n```",
                 youtube: %{mode: :embedlite}
               )

      assert html =~ ~s(allow=")
      assert html =~ "encrypted-media"
      assert html =~ "picture-in-picture"
    end

    test "excludes forbidden allow attributes" do
      assert {:ok, html} =
               to_html(
                 "```video-embed source=youtube\ndQw4w9WgXcQ\n```",
                 youtube: %{mode: :embedlite}
               )

      refute html =~ "accelerometer"
      refute html =~ "gyroscope"
    end

    test "includes autoplay in allow when autoplay=true" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 autoplay=true
                 ```
                 """,
                 youtube: %{mode: :embedlite}
               )

      assert html =~ ~r/allow="[^"]*autoplay/
    end

    test "excludes autoplay from allow when autoplay=false" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 autoplay=false
                 ```
                 """,
                 youtube: %{mode: :embedlite}
               )

      refute html =~ ~r/allow="[^"]*autoplay/
    end

    test "includes parameters in iframe src query string" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 start=30
                 end=60
                 ```
                 """,
                 youtube: %{mode: :embedlite}
               )

      assert html =~ "embedlite.com/embed/dQw4w9WgXcQ?"
      assert html =~ "start=30"
      assert html =~ "end=60"
    end

    test "uses title in iframe title attribute" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 title=Test Video
                 ```
                 """,
                 youtube: %{mode: :embedlite}
               )

      assert html =~ ~s(title="Test Video")
    end

    test "injects CSS when use_default_css is true" do
      assert {:ok, html} =
               to_html(
                 "```video-embed source=youtube\ndQw4w9WgXcQ\n```",
                 youtube: %{mode: :embedlite, use_default_css: true}
               )

      assert html =~ "<style>"
      refute html =~ "<script>"
    end

    test "injects nothing when use_default_css is false" do
      assert {:ok, html} =
               to_html(
                 "```video-embed source=youtube\ndQw4w9WgXcQ\n```",
                 youtube: %{mode: :embedlite, use_default_css: false}
               )

      refute html =~ "<style>"
      refute html =~ "<script>"
    end
  end

  describe "edge cases" do
    test "handles empty video block" do
      assert {:ok, html} = to_html("```video-embed source=youtube\n```")

      assert html =~ "<code"
      refute html =~ "video-embed--"
    end

    test "supports {{ title }} placeholder in button-text" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               title=My Video
               button-text=Watch {{ title }} Now
               ```
               """)

      assert html =~ "Watch My Video Now"
    end

    test "supports {{ title }} placeholder in button-aria-label" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               title=My Video
               button-aria-label=Click to play {{ title }}
               ```
               """)

      assert html =~ ~s(aria-label="Click to play My Video")
    end

    test "uses config button_text default" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 title=My Video
                 ```
                 """,
                 youtube: %{button_text: "Watch {{ title }}"}
               )

      assert html =~ "Watch My Video"
    end

    test "uses config button_aria_label default" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 title=My Video
                 ```
                 """,
                 youtube: %{button_aria_label: "Start {{ title }}"}
               )

      assert html =~ ~s(aria-label="Start My Video")
    end

    test "parameter overrides config button_text" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 title=My Video
                 button-text=Override
                 ```
                 """,
                 youtube: %{button_text: "Config Default"}
               )

      assert html =~ "Override"
      refute html =~ "Config Default"
    end

    test "extracts video ID with leading whitespace" do
      assert {:ok, html} = to_html("```video-embed source=youtube\n  dQw4w9WgXcQ\n```")

      assert html =~ ~s(data-video-embed-id="dQw4w9WgXcQ")
    end

    test "extracts video ID with trailing whitespace" do
      assert {:ok, html} = to_html("```video-embed source=youtube\ndQw4w9WgXcQ  \n```")

      assert html =~ ~s(data-video-embed-id="dQw4w9WgXcQ")
    end

    test "extracts video ID with leading empty lines" do
      assert {:ok, html} = to_html("```video-embed source=youtube\n\n\ndQw4w9WgXcQ\n```")

      assert html =~ ~s(data-video-embed-id="dQw4w9WgXcQ")
    end
  end

  describe "mode parameter override" do
    test "ignores invalid mode parameter" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               dQw4w9WgXcQ
               mode=invalid
               ```
               """)

      # Should leave as code block since provider is invalid
      assert html =~ "<code"
      refute html =~ "video-embed--"
    end

    test "overrides config provider :local with mode=embedlite" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 mode=embedlite
                 ```
                 """,
                 youtube: %{mode: :local}
               )

      # Should use `embedlite` mode despite config saying local
      assert html =~ "video-embed--embedlite"
      assert html =~ "<iframe"
      refute html =~ "video-embed__thumbnail"
    end

    test "overrides config provider :embedlite with mode=local" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 dQw4w9WgXcQ
                 mode=local
                 ```
                 """,
                 youtube: %{mode: :embedlite}
               )

      # Should use local mode despite config saying `embedlite`
      assert html =~ "video-embed--youtube"
      assert html =~ "video-embed__thumbnail"
      refute html =~ "<iframe"
    end

    test "respects mode parameter order in document" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 J9INnMMwvnk
                 mode=embedlite
                 ```

                 ```video-embed source=youtube
                 1bt-FHaFVH8
                 mode=local
                 ```
                 """,
                 youtube: %{mode: :local}
               )

      assert {embedlite_pos, _} = :binary.match(html, "embedlite.com/embed/J9INnMMwvnk")
      assert {local_pos, _} = :binary.match(html, ~s(data-video-embed-id="1bt-FHaFVH8"))

      assert embedlite_pos < local_pos
    end

    test "merges flags across mixed modes - script stays true" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 J9INnMMwvnk
                 mode=embedlite
                 ```

                 ```video-embed source=youtube
                 1bt-FHaFVH8
                 mode=local
                 ```

                 ```video-embed source=youtube
                 Tm7pZaT9EOs
                 mode=embedlite
                 ```
                 """,
                 youtube: %{mode: :embedlite, use_default_css: false}
               )

      # Should inject script because local mode was used
      assert html =~ "<script>"
      # Should not inject CSS because `use_default_css` is false
      refute html =~ "<style>"
    end

    test "merges flags across mixed modes - css stays true" do
      assert {:ok, html} =
               to_html(
                 """
                 ```video-embed source=youtube
                 J9INnMMwvnk
                 mode=embedlite
                 ```

                 ```video-embed source=youtube
                 1bt-FHaFVH8
                 mode=local
                 ```

                 ```video-embed source=youtube
                 Tm7pZaT9EOs
                 mode=embedlite
                 ```
                 """,
                 youtube: %{mode: :embedlite, use_default_css: true}
               )

      # Should inject both script and CSS
      assert html =~ "<script>"
      assert html =~ "<style>"
    end
  end

  describe "validation" do
    for id <- ~w(dQw4w9WgXcQ dQw4w9WgXcQ1 dQw4w9WgX-_Q1) do
      test "accepts #{String.length(id)}-character video ID #{id}" do
        assert {:ok, html} = to_html("```video-embed source=youtube\n#{unquote(id)}\n```")
        assert html =~ ~s(data-video-embed-id="#{unquote(id)}")
      end
    end

    for {label, id} <- [
          {"too short", "dQw4w9WgXc"},
          {"too long", "dQw4w9WgXcQ123"},
          {"quote", ~s(dQw4w9WgX"Q)},
          {"angle bracket", "dQw4w9WgX<Q"}
        ] do
      test "rejects video ID (#{label})" do
        assert_invalid(
          "```video-embed source=youtube\n#{unquote(id)}\n```",
          {:invalid_video_id, unquote(id)}
        )
      end
    end

    test "rejects unknown parameter" do
      assert_invalid(block("bogus=1"), {:unknown_parameter, "bogus"})
    end

    test "rejects line without =" do
      assert_invalid(block("start"), {:invalid_line, "start"})
    end

    for key <- ~w(start end) do
      test "rejects non-integer #{key}" do
        assert_invalid(block("#{unquote(key)}=1:30"), {:invalid_parameter, unquote(key), "1:30"})
      end
    end

    for key <- ~w(autoplay mute loop) do
      test "rejects non-boolean #{key}" do
        assert_invalid(block("#{unquote(key)}=yes"), {:invalid_parameter, unquote(key), "yes"})
      end
    end

    test "rejects invalid controls" do
      assert_invalid(block("controls=maybe"), {:invalid_parameter, "controls", "maybe"})
    end

    test "rejects invalid mode" do
      assert_invalid(block("mode=invalid"), {:invalid_parameter, "mode", "invalid"})
    end

    test "rejects end not greater than start" do
      assert_invalid(block("start=60\nend=60"), {:invalid_range, "60", "60"})
    end

    test "trims whitespace around = in parameters" do
      assert {:ok, html} = to_html(block("start = 30"))
      assert html =~ "start=30"
    end
  end

  describe "escaping" do
    @hostile ~s[x" onerror="alert(1)<script>alert(2)</script>]

    test "escapes and strips title in local mode attributes and heading" do
      assert {:ok, html} = to_html(block("title=#{@hostile}"))

      refute html =~ "<script>alert"
      refute html =~ ~s(" onerror=")
      assert html =~ ~s[alt="x&quot; onerror=&quot;alert(1)alert(2)"]

      assert html =~
               ~s[<h3 class="video-embed__title">x&quot; onerror=&quot;alert(1)alert(2)</h3>]

      assert html =~ ~s[aria-label="Play video: x&quot; onerror=&quot;alert(1)alert(2)"]
    end

    test "escapes and strips title in embedlite iframe title" do
      assert {:ok, html} = to_html(block("title=#{@hostile}"), youtube: %{mode: :embedlite})

      refute html =~ "<script>alert"
      assert html =~ ~s[title="x&quot; onerror=&quot;alert(1)alert(2)"]
    end

    test "title markdown is literal in button text and consent message" do
      assert {:ok, html} =
               to_html(block("title=[x](https://example.com) *y*"),
                 youtube: %{consent_message: "About {{ title }}"}
               )

      refute html =~ "<a href"
      refute html =~ "<em>"
      assert html =~ "About [x](https://example.com) *y*"
    end

    test "strips tags and escapes button-aria-label" do
      assert {:ok, html} = to_html(block(~s(button-aria-label=Go "<b>now</b>")))

      assert html =~ ~s(aria-label="Go &quot;now&quot;")
    end

    test "escapes query separators in data-video-embed-params" do
      assert {:ok, html} = to_html(block("start=30\nend=60"))

      assert html =~ ~s(data-video-embed-params="end=60&amp;start=30")
    end

    test "escapes query separators in embedlite src" do
      assert {:ok, html} = to_html(block("start=30\nend=60"), youtube: %{mode: :embedlite})

      assert html =~ "embedlite.com/embed/dQw4w9WgXcQ?end=60&amp;start=30"
    end

    test "excludes mode from query string" do
      assert {:ok, html} = to_html(block("mode=embedlite\nstart=30"))

      refute html =~ "mode=embedlite\""
      refute html =~ ~r/embedlite\.com\/embed\/[^"]*mode=/
    end
  end

  defp block(params) do
    "```video-embed source=youtube\ndQw4w9WgXcQ\n#{params}\n```"
  end

  defp assert_invalid(markdown, reason) do
    test_pid = self()

    assert {:ok, html} =
             MDEx.to_html(markdown,
               plugins: [{MDExVideoEmbed, on_invalid: &send(test_pid, {:invalid, &1})}]
             )

    assert html =~ "<code"
    refute html =~ "video-embed--"
    assert_received {:invalid, {message, %{source: "youtube", reason: ^reason}}}
    assert message =~ "Invalid video-embed block (source=youtube): "
  end

  defp to_html(markdown, options \\ [])

  defp to_html(markdown, []) do
    MDEx.to_html(markdown, plugins: [MDExVideoEmbed])
  end

  defp to_html(markdown, options) do
    MDEx.to_html(markdown, plugins: [{MDExVideoEmbed, options}])
  end
end
