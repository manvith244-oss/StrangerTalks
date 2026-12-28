defmodule StrangertalksNew.ReconnectCodes do
  @moduledoc """
  Generates and redeems temporary 24-hour mutual reconnect codes (`XXXX-XXXX`).
  Only stores SHA-256 hashes of codes, and only issues a code once both people
  have opted in to "Would talk again".
  """

  alias StrangertalksNew.{AppConfig, MatchingRules, Repo}

  # Excludes ambiguous characters (0, O, 1, I) so codes are easy to type on a phone.
  @alphabet ~c"ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
  @table "reconnect_codes"

  @doc """
  Issues a single-use 24-hour reconnect code for a mutually opted-in conversation.
  Returns `{:ok, %{code: "XXXX-XXXX", expires_at: iso8601}}` or `{:error, reason}`.
  """
  def issue_for_mutual_conversation(conversation_id, participant_a_id, participant_b_id) do
    if AppConfig.enabled?(:reconnect_code_enabled) do
      cfg = AppConfig.reconnect()
      raw_code = generate_code(cfg.code_length)
      code_hash = hash_code(raw_code)
      now = DateTime.utc_now()
      expires_at = DateTime.add(now, cfg.code_ttl_seconds, :second)

      with {:ok, conv_bin} <- Ecto.UUID.dump(conversation_id),
           {:ok, a_bin} <- Ecto.UUID.dump(participant_a_id),
           {:ok, b_bin} <- Ecto.UUID.dump(participant_b_id) do
        sql = """
        INSERT INTO #{@table}
          (id, conversation_id, code_hash, participant_a_id, participant_b_id, expires_at, inserted_at)
        VALUES ($1, $2, $3, $4, $5, $6, $7)
        """

        case Repo.query(sql, [
               Ecto.UUID.bingenerate(),
               conv_bin,
               code_hash,
               a_bin,
               b_bin,
               DateTime.to_naive(expires_at),
               DateTime.to_naive(now)
             ]) do
          {:ok, _} ->
            {:ok, %{code: format_code(raw_code), expires_at: DateTime.to_iso8601(expires_at)}}

          {:error, reason} ->
            {:error, reason}
        end
      end
    else
      {:error, :disabled}
    end
  end

  @doc """
  Validates and redeems a reconnect code for one of the two original participants.
  Respects blocks/safety vetos before allowing reconnect.
  """
  def redeem(raw_input, participant_id) when is_binary(raw_input) and is_binary(participant_id) do
    code_hash = raw_input |> normalize_code() |> hash_code()
    now = DateTime.utc_now() |> DateTime.to_naive()

    with {:ok, user_bin} <- Ecto.UUID.dump(participant_id),
         {:ok, %{rows: [[id_bin, a_bin, b_bin]]}} <-
           Repo.query(
             """
             SELECT id, participant_a_id, participant_b_id
             FROM #{@table}
             WHERE code_hash = $1
               AND redeemed_at IS NULL
               AND expires_at > $2
               AND (participant_a_id = $3 OR participant_b_id = $3)
             LIMIT 1
             """,
             [code_hash, now, user_bin]
           ),
         {:ok, a_id} <- Ecto.UUID.load(a_bin),
         {:ok, b_id} <- Ecto.UUID.load(b_bin),
         false <- MatchingRules.check_safety_veto?(a_id, b_id) do
      other_id = if participant_id == a_id, do: b_id, else: a_id

      _ = Repo.query("UPDATE #{@table} SET redeemed_at = $1 WHERE id = $2", [now, id_bin])

      {:ok, %{status: "valid", partner_participant_id: other_id}}
    else
      true -> {:error, :relationship_unavailable}
      _ -> {:error, :reconnect_code_invalid}
    end
  end

  def redeem(_, _), do: {:error, :reconnect_code_invalid}

  @doc "Formats an 8-character code as XXXX-XXXX for easy reading on mobile."
  def format_code(code) when is_binary(code) and byte_size(code) == 8 do
    String.slice(code, 0, 4) <> "-" <> String.slice(code, 4, 4)
  end

  def format_code(code), do: code

  @doc "Normalizes user input (uppercase, alphanumeric only)."
  def normalize_code(input) when is_binary(input) do
    input |> String.upcase() |> String.replace(~r/[^A-Z0-9]/, "")
  end

  @doc "Hashes a normalized code with SHA-256 (we never store plaintext codes)."
  def hash_code(normalized) when is_binary(normalized) do
    :crypto.hash(:sha256, normalized) |> Base.encode16(case: :lower)
  end

  defp generate_code(length) do
    :crypto.strong_rand_bytes(length)
    |> :binary.bin_to_list()
    |> Enum.map(&Enum.at(@alphabet, rem(&1, length(@alphabet))))
    |> List.to_string()
  end
end
