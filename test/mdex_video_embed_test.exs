defmodule MDExVideoEmbedTest do
  use ExUnit.Case, async: true

  defmodule Tap do
    @moduledoc false
    def tap(event, pid), do: send(pid, {:tapped, event})
  end

  describe "attach/2" do
    test "accepts empty configuration" do
      assert get_video_embed_options() == %{}
    end

    test "validates known provider configuration" do
      assert %{"youtube" => _config} = get_video_embed_options(youtube: %{})
    end

    test "validates known provider configuration (invalid result)" do
      assert_raise ArgumentError,
                   ~r/Invalid configuration for youtube: "Configuration must be a map/,
                   fn ->
                     attach(youtube: :invalid)
                   end
    end

    test "skips unknown provider configuration" do
      options = get_video_embed_options(notatube: %{provider: :local})
      refute Map.has_key?(options, "notatube")
    end

    defp attach(options) do
      [markdown: "test"]
      |> MDEx.new()
      |> MDExVideoEmbed.attach(options)
    end

    defp get_video_embed_options(options \\ []) do
      options
      |> attach()
      |> MDEx.Document.get_option(:video_embed_options)
    end
  end

  describe "code block transformation" do
    test "transforms known provider blocks" do
      assert {:ok, html} = to_html("```video-embed source=youtube\ndQw4w9WgXcQ\n```")

      assert html =~ "video-embed"
      refute html =~ "<code>"
    end

    test "leaves unknown provider blocks unchanged" do
      assert {:ok, html} = to_html("```video-embed source=notatube\ndQw4w9WgXcQ\n```")

      assert html =~ "<code"
      refute html =~ "video-embed--"
    end

    test "leaves blank provider blocks unchanged" do
      assert {:ok, html} = to_html("```video-embed source=\ndQw4w9WgXcQ\n```")

      assert html =~ "<code"
      refute html =~ "video-embed--"
    end

    test "leaves blocks without source parameter unchanged" do
      assert {:ok, html} = to_html("```video-embed\ndQw4w9WgXcQ\n```")

      assert html =~ "<code"
      refute html =~ "video-embed--"
    end

    test "leaves blocks with invalid source parameters unchanged" do
      assert {:ok, html} = to_html("```video-embed src=xyz\ndQw4w9WgXcQ\n```")
      assert html =~ "<code"
      refute html =~ "video-embed--"
    end

    test "processes multiple blocks independently" do
      assert {:ok, html} =
               to_html("""
               ```video-embed source=youtube
               J9INnMMwvnk
               ```

               ```video-embed source=youtube
               1bt-FHaFVH8
               ```
               """)

      assert html =~ "J9INnMMwvnk"
      assert html =~ "1bt-FHaFVH8"
      refute html =~ "<code>"
    end

    test "preserves surrounding markdown" do
      assert {:ok, html} =
               to_html("""
               # Heading

               ```video-embed source=youtube
               dQw4w9WgXcQ
               ```

               Paragraph.
               """)

      assert html =~ "<h1>Heading"
      assert html =~ "video-embed"
      assert html =~ "Paragraph"
    end
  end

  describe "on_invalid" do
    import ExUnit.CaptureLog

    test "is not called for valid blocks" do
      assert {:ok, _html} =
               to_html("```video-embed source=youtube\ndQw4w9WgXcQ\n```",
                 on_invalid: &flunk(inspect(&1))
               )
    end

    test "nil does nothing" do
      assert {:ok, html} =
               to_html("```video-embed source=notatube\ndQw4w9WgXcQ\n```", on_invalid: nil)

      assert html =~ "<code"
    end

    test "function receives missing source" do
      assert {nil, :missing_source} = report("```video-embed\ndQw4w9WgXcQ\n```")
    end

    test "function receives invalid source" do
      assert {nil, {:invalid_source, "src=xyz"}} =
               report("```video-embed src=xyz\ndQw4w9WgXcQ\n```")
    end

    test "function receives unknown source" do
      assert {"notatube", {:unknown_source, "notatube"}} =
               report("```video-embed source=notatube\ndQw4w9WgXcQ\n```")
    end

    test "function receives provider errors" do
      assert {"youtube", :empty_block} = report("```video-embed source=youtube\n```")
    end

    test "does not report non-video code blocks" do
      test_pid = self()
      assert {:ok, _} = to_html("```elixir\n:ok\n```", on_invalid: &send(test_pid, &1))
      refute_received _
    end

    test "mfa form passes extra args" do
      assert {:ok, _} =
               to_html("```video-embed source=notatube\nx\n```",
                 on_invalid: {__MODULE__.Tap, :tap, [self()]}
               )

      assert_received {:tapped,
                       {"Invalid video-embed block (source=notatube): unknown source \"notatube\"",
                        _}}
    end

    test "warn_invalid/1 logs a warning" do
      log =
        capture_log(fn ->
          to_html("```video-embed source=notatube\nx\n```",
            on_invalid: &MDExVideoEmbed.warn_invalid/1
          )
        end)

      assert log =~ "[warning]"
      assert log =~ ~s[Invalid video-embed block (source=notatube): unknown source "notatube"]
    end

    test "raise_invalid/1 raises InvalidBlockError" do
      error =
        assert_raise MDExVideoEmbed.InvalidBlockError, fn ->
          MDEx.to_html!("```video-embed source=notatube\nx\n```",
            plugins: [{MDExVideoEmbed, on_invalid: {MDExVideoEmbed, :raise_invalid, []}}]
          )
        end

      assert error.message =~ "unknown source"

      assert %{source: "notatube", reason: {:unknown_source, "notatube"}, content: "x\n"} =
               error.details
    end

    test "rejects invalid option values" do
      for value <- [:warn, "x", fn -> :ok end, {Kernel, :nonexistent_function, []}] do
        assert_raise ArgumentError, ~r/Invalid :on_invalid option/, fn ->
          [markdown: "test"] |> MDEx.new() |> MDExVideoEmbed.attach(on_invalid: value)
        end
      end
    end

    defp report(markdown) do
      test_pid = self()
      assert {:ok, html} = to_html(markdown, on_invalid: &send(test_pid, &1))
      assert html =~ "<code"
      assert_received {message, %{source: source, reason: reason}}
      assert message =~ "Invalid video-embed block"
      {source, reason}
    end
  end

  defp to_html(markdown, options \\ [])

  defp to_html(markdown, []) do
    MDEx.to_html(markdown, plugins: [MDExVideoEmbed])
  end

  defp to_html(markdown, options) do
    MDEx.to_html(markdown, plugins: [{MDExVideoEmbed, options}])
  end
end
