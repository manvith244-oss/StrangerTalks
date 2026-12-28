defmodule StrangertalksNew.TrustScore do
  @moduledoc """
  Silent, non-content server-side trust score.
  Uses only behavioral outcomes (completed chats vs. instant skips, rate-limit
  trips, and blocks/reports) to softly weight MatchmakingEngine priority.
  Never stores message content and never exposes scores to clients.
  """

  alias StrangertalksNew.{AppConfig, Repo}

  @table "participant_trust_scores"

  @doc "Returns a participant's current score, defaulting to `AppConfig.trust().default_score`."
  def get_score(participant_id) when is_binary(participant_id) do
    cfg = AppConfig.trust()

    if AppConfig.enabled?(:silent_trust_enabled) do
      case Ecto.UUID.dump(participant_id) do
        {:ok, dumped_id} ->
          case Repo.query("SELECT score FROM #{@table} WHERE participant_id = $1", [dumped_id]) do
            {:ok, %{rows: [[score]]}} when is_integer(score) -> score
            _ -> cfg.default_score
          end

        :error ->
          cfg.default_score
      end
    else
      cfg.default_score
    end
  rescue
    _ -> AppConfig.trust().default_score
  end

  def get_score(_), do: AppConfig.trust().default_score

  @doc """
  Records a non-content outcome (`:completed_chat`, `:instant_skip`,
  `:rate_limit_trip`, or `:blocked_or_reported`). Fails softly so chat never crashes.
  """
  def record_event(participant_id, event)
      when is_binary(participant_id) and
             event in [:completed_chat, :instant_skip, :rate_limit_trip, :blocked_or_reported] do
    if AppConfig.enabled?(:silent_trust_enabled) do
      cfg = AppConfig.trust()
      delta = Map.fetch!(cfg.weights, event)
      column = counter_column(event)

      with {:ok, dumped_id} <- Ecto.UUID.dump(participant_id) do
        now = DateTime.utc_now() |> DateTime.to_naive()

        sql = """
        INSERT INTO #{@table} (participant_id, score, #{column}, updated_at)
        VALUES ($1, GREATEST($2, LEAST($3, $4 + $5)), 1, $6)
        ON CONFLICT (participant_id) DO UPDATE SET
          score = GREATEST($2, LEAST($3, #{@table}.score + $5)),
          #{column} = #{@table}.#{column} + 1,
          updated_at = $6
        """

        _ =
          Repo.query(sql, [dumped_id, cfg.min_score, cfg.max_score, cfg.default_score, delta, now])

        :ok
      end
    else
      :ok
    end
  rescue
    _ -> :ok
  end

  def record_event(_participant_id, _event), do: :ok

  @doc """
  Soft matchmaking boost when two participants are in the same or adjacent trust band.
  Never hard-blocks anyone from finding a conversation.
  """
  def pair_bonus(id_a, id_b) when is_binary(id_a) and is_binary(id_b) do
    if AppConfig.enabled?(:silent_trust_enabled) do
      cfg = AppConfig.trust()
      bucket_a = div(get_score(id_a), cfg.bucket_width)
      bucket_b = div(get_score(id_b), cfg.bucket_width)

      if abs(bucket_a - bucket_b) <= 1, do: AppConfig.matching().trust_match_bonus, else: 0
    else
      0
    end
  end

  def pair_bonus(_a, _b), do: 0

  defp counter_column(:completed_chat), do: "completed_chats"
  defp counter_column(:instant_skip), do: "instant_skips"
  defp counter_column(:rate_limit_trip), do: "rate_limit_trips"
  defp counter_column(:blocked_or_reported), do: "safety_flags"
end
