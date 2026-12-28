defmodule StrangertalksNew.ConversationLanguages do
  @moduledoc "Clean English-only conversation default (te/hi catalog split removed)."

  @supported ~w(en)

  def supported, do: @supported

  def normalize(nil), do: {:ok, "en"}

  def normalize(value) when is_binary(value) do
    case value |> String.trim() |> String.downcase() do
      "" -> {:ok, "en"}
      "en" -> {:ok, "en"}
      _ -> {:error, :invalid_conversation_language}
    end
  end

  def normalize(_value), do: {:error, :invalid_conversation_language}
end
