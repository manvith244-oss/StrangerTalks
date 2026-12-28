defmodule StrangertalksNew.Repo.Migrations.CreateParticipantTrustAndReconnectCodes do
  use Ecto.Migration

  @api_roles ~w(anon authenticated service_role)

  def up do
    # Non-content server-side trust score for soft matchmaking priority.
    create table(:participant_trust_scores, primary_key: false) do
      add :participant_id,
          references(:participants,
            column: :participant_id,
            type: :binary_id,
            on_delete: :delete_all
          ),
          primary_key: true

      add :score, :integer, null: false, default: 100
      add :completed_chats, :integer, null: false, default: 0
      add :instant_skips, :integer, null: false, default: 0
      add :rate_limit_trips, :integer, null: false, default: 0
      add :safety_flags, :integer, null: false, default: 0
      add :updated_at, :utc_datetime_usec, null: false
    end

    # Temporary 24-hour mutual reconnect codes (SHA-256 hashed, never plaintext).
    create table(:reconnect_codes, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :conversation_id, :binary_id, null: false
      add :code_hash, :string, size: 64, null: false
      add :participant_a_id, :binary_id, null: false
      add :participant_b_id, :binary_id, null: false
      add :expires_at, :utc_datetime_usec, null: false
      add :redeemed_at, :utc_datetime_usec
      add :inserted_at, :utc_datetime_usec, null: false
    end

    create unique_index(:reconnect_codes, [:code_hash])
    create index(:reconnect_codes, [:expires_at])

    # Match existing Supabase Data API boundary: RLS on + no role access.
    for table <- ~w(participant_trust_scores reconnect_codes) do
      execute("ALTER TABLE public.#{table} ENABLE ROW LEVEL SECURITY")

      for role <- @api_roles do
        execute("""
        DO $$
        BEGIN
          IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = '#{role}') THEN
            EXECUTE 'REVOKE ALL PRIVILEGES ON TABLE public.#{table} FROM #{role}';
          END IF;
        END
        $$;
        """)
      end
    end
  end

  def down do
    drop table(:reconnect_codes)
    drop table(:participant_trust_scores)
  end
end
