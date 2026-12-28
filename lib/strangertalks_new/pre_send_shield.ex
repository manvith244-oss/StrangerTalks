defmodule StrangertalksNew.PreSendShield do
  @moduledoc """
  Fast, zero-cost, rule-based pre-send filter run before broadcasting a message.
  Never calls an external API and never stores or logs message text.
  """

  alias StrangertalksNew.AppConfig

  @doc """
  Checks text against link, slur, and spam rules from `AppConfig`.
  Returns `:ok` or `{:block, reason_atom, gentle_sender_prompt}`.
  """
  def check(text) when is_binary(text) do
    if AppConfig.enabled?(:pre_send_shield_enabled) do
      cfg = AppConfig.shield()
      lower = String.downcase(text)

      cond do
        Map.get(cfg, :block_links, true) and contains_link?(lower, cfg.link_domains) ->
          {:block, :link, cfg.prompts.link}

        Map.get(cfg, :block_slurs, true) and contains_blocked_term?(lower, cfg.blocked_terms) ->
          {:block, :slur, cfg.prompts.slur}

        Map.get(cfg, :block_spam, true) and looks_like_spam?(text, cfg) ->
          {:block, :spam, cfg.prompts.spam}

        true ->
          :ok
      end
    else
      :ok
    end
  end

  def check(_), do: :ok

  defp contains_link?(lower, link_domains) do
    Enum.any?(link_domains, &String.contains?(lower, &1)) or
      Regex.match?(~r/\b[a-z0-9-]+\.(com|net|org|io|co|gg|me|xyz|ly|tv)\/\S*/i, lower)
  end

  defp contains_blocked_term?(lower, blocked_terms) do
    Enum.any?(blocked_terms, fn term ->
      pattern = ~r/\b#{Regex.escape(term)}\b/i
      Regex.match?(pattern, lower)
    end)
  end

  defp looks_like_spam?(text, cfg) do
    repeated_char_re = ~r/(.)\1{#{cfg.max_repeated_chars},}/u
    words = String.split(String.downcase(text), ~r/\s+/, trim: true)

    max_word_repeat =
      words
      |> Enum.frequencies()
      |> Map.values()
      |> Enum.max(fn -> 0 end)

    Regex.match?(repeated_char_re, text) or
      (length(words) >= cfg.max_repeated_words and max_word_repeat >= cfg.max_repeated_words)
  end
end
