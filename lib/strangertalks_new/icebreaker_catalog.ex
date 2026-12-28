defmodule StrangertalksNew.IcebreakerCatalog do
  @moduledoc """
  Optional, English-only filler lines backed by `AppConfig`.
  Chats open clean with NO forced icebreaker banner. Participants can tap the
  quiet "Stuck?" corner button to pull a casual line privately for themselves.
  """

  alias StrangertalksNew.AppConfig

  def languages, do: ["en"]

  # Returning nil ensures chats always open clean with no forced card.
  def identity_for(_conversation_id), do: nil
  def identity_for(_conversation_id, _language), do: nil

  def identities do
    AppConfig.stuck_fillers()
    |> Enum.with_index(1)
    |> Enum.map(fn {_text, idx} -> "en/filler-#{idx}" end)
  end

  def identities("en"), do: identities()
  def identities(_language), do: []

  def fetch("en/filler-" <> idx_str) do
    with {idx, ""} <- Integer.parse(idx_str),
         true <- idx >= 1,
         text when is_binary(text) <- Enum.at(AppConfig.stuck_fillers(), idx - 1) do
      {:ok, %{language: "en", text: text}}
    else
      _ -> {:error, :unknown_identity}
    end
  end

  def fetch(_identity), do: {:error, :unknown_identity}

  def approved?(identity), do: match?({:ok, _item}, fetch(identity))

  def random_filler, do: AppConfig.random_filler()
end
