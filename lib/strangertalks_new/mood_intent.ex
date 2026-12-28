defmodule StrangertalksNew.MoodIntent do
  @moduledoc """
  Handles optional mood tag + 1-line opener before matching.
  Reuses the existing `queue_states.intent_vibe_vector` map so we don't need
  extra columns or separate queues.
  """

  alias StrangertalksNew.{AppConfig, PreSendShield}

  @doc """
  Validates an optional mood tag and optional 1-line opener.
  Returns `{:ok, %{mood_tag: tag_or_nil, opener: opener_or_nil}}` or `{:error, reason}`.
  """
  def normalize(params) when is_map(params) do
    with {:ok, mood_tag} <- normalize_tag(Map.get(params, "mood_tag")),
         {:ok, opener} <- normalize_opener(Map.get(params, "opener")) do
      {:ok, %{mood_tag: mood_tag, opener: opener}}
    end
  end

  def normalize(_), do: {:ok, %{mood_tag: nil, opener: nil}}

  @doc """
  Builds the durable non-content map saved in `queue_states.intent_vibe_vector`.
  Only the mood tag is persisted durably; openers stay in memory only.
  """
  def to_vibe_vector(mood_tag) do
    %{"mood_tag" => mood_tag || "any"}
  end

  @doc """
  Soft matching boost when both participants picked the same mood tag.
  Returns 0 when either user skipped picking a mood so everyone stays in one pool.
  """
  def match_bonus(tag_a, tag_b)
      when is_binary(tag_a) and is_binary(tag_b) and tag_a != "" and tag_a == tag_b do
    AppConfig.matching().mood_match_bonus
  end

  def match_bonus(_tag_a, _tag_b), do: 0

  defp normalize_tag(nil), do: {:ok, nil}
  defp normalize_tag(""), do: {:ok, nil}

  defp normalize_tag(tag) when is_binary(tag) do
    if AppConfig.enabled?(:mood_tags_enabled) do
      clean = tag |> String.trim() |> String.downcase()
      if clean in AppConfig.mood_tag_ids(), do: {:ok, clean}, else: {:error, :invalid_mood_tag}
    else
      {:ok, nil}
    end
  end

  defp normalize_tag(_), do: {:error, :invalid_mood_tag}

  defp normalize_opener(nil), do: {:ok, nil}

  defp normalize_opener(opener) when is_binary(opener) do
    if AppConfig.enabled?(:optional_opener_enabled) do
      clean =
        opener
        |> String.replace(~r/[\r\n]+/, " ")
        |> String.trim()

      cond do
        clean == "" ->
          {:ok, nil}

        String.length(clean) > AppConfig.opener_max_chars() ->
          {:error, :opener_too_long}

        true ->
          case PreSendShield.check(clean) do
            :ok -> {:ok, clean}
            {:block, _reason, prompt} -> {:error, {:shield_blocked, prompt}}
          end
      end
    else
      {:ok, nil}
    end
  end

  defp normalize_opener(_), do: {:error, :invalid_opener}
end
