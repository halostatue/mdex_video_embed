defmodule MDExVideoEmbed.InvalidBlockError do
  @moduledoc """
  Raised by `MDExVideoEmbed.raise_invalid/1` for a `video-embed` block that cannot be
  rendered.

  `details` is an `t:MDExVideoEmbed.invalid_details/0` map.
  """

  defexception [:message, :details]

  @type t :: %__MODULE__{message: String.t(), details: MDExVideoEmbed.invalid_details()}
end
