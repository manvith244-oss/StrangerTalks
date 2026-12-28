Code.require_file("wt07_backup_semantic_schema_verifier_test.exs", __DIR__)

defmodule StrangertalksNew.RprProductionMigrationWorkflowContractTest do
  use ExUnit.Case, async: true

  @rehearsal_path ".github/workflows/rpr-production-migration-closure.yml"
  @live_path ".github/workflows/rpr-production-migration-live.yml"
  @backup_path ".github/workflows/postgres-r2-backup.yml"
  @bundled_ca "priv/certs/supabase-prod-ca-2021.crt"
  @migration_tree "20219b3127b08e9db677d2251a0cdcefae3fa4a1"
  @owner_actor "manvith244-oss"

  test "PR rehearsal is incapable of receiving production secrets or mutating production" do
    workflow = File.read!(@rehearsal_path)

    assert workflow =~ "pull_request:"
    assert workflow =~ "EXPECTED_MIGRATIONS_TREE: \"#{@migration_tree}\""
    assert workflow =~ "git rev-parse HEAD:priv/repo/migrations"
    refute workflow =~ "workflow_dispatch:"
    refute workflow =~ "secrets.SUPABASE_DATABASE_URL"
    refute workflow =~ "secrets: inherit"
    refute workflow =~ "migrate-production:"
    refute workflow =~ "APPLY_STRANGERTALKS_PRODUCTION_MIGRATIONS"
  end

  test "live migration is dispatch-only and owner-gated at the job boundary before secrets" do
    workflow = File.read!(@live_path)

    assert workflow =~ "workflow_dispatch:"
    refute workflow =~ "pull_request:"
    assert workflow =~ "APPLY_STRANGERTALKS_PRODUCTION_MIGRATIONS"
    assert workflow =~ "expected_main_sha"
    assert workflow =~ "EXPECTED_MIGRATIONS_TREE: \"#{@migration_tree}\""
    assert workflow =~ "git rev-parse HEAD:priv/repo/migrations"
    assert workflow =~ "test \"$GITHUB_REF\" = \"refs/heads/main\""
    assert workflow =~ "test \"${{ inputs.expected_main_sha }}\" = \"$GITHUB_SHA\""
    assert workflow =~ @bundled_ca
    assert workflow =~ "PGSSLMODE=verify-full"
    assert workflow =~ "PGSSLROOTCERT"
    assert workflow =~ "sslmode"
    assert workflow =~ "sslrootcert"
    assert workflow =~ "urlsplit"
    assert workflow =~ "parse_qsl"
    refute workflow =~ "SUPABASE_CA_URL"

    owner_gate =
      "github.actor == '#{@owner_actor}' && github.triggering_actor == '#{@owner_actor}' && github.ref == 'refs/heads/main'"

    assert workflow =~
             ~r/backup-before-live-migration:\n\s+if:.*#{Regex.escape(owner_gate)}.*\n\s+uses: .*postgres-r2-backup\.yml\n\s+secrets: inherit/

    assert workflow =~
             ~r/migrate-production:\n\s+if:.*#{Regex.escape(owner_gate)}.*\n\s+needs: backup-before-live-migration\n\s+runs-on:/
  end

  test "backup workflow allows only owner-gated manual dispatch and gates reusable secret access" do
    workflow = File.read!(@backup_path)

    assert workflow =~ "workflow_call:"
    assert workflow =~ "schedule:"
    assert workflow =~ "workflow_dispatch:"
    assert workflow =~ "github.actor == '#{@owner_actor}'"
    assert workflow =~ "github.ref == 'refs/heads/main'"
    assert workflow =~ "ref: ${{ github.sha }}"
    assert workflow =~ @bundled_ca
    assert workflow =~ "PGSSLMODE=verify-full"
    assert workflow =~ "PGSSLROOTCERT"
    assert workflow =~ "sslmode"
    assert workflow =~ "sslrootcert"
    assert workflow =~ "urlsplit"
    assert workflow =~ "parse_qsl"

    assert workflow =~
             ~r/backup-restore-proof:\n\s+if:.*github\.event_name == 'schedule'.*github\.actor == '#{@owner_actor}'.*github\.triggering_actor == '#{@owner_actor}'.*github\.ref == 'refs\/heads\/main'.*\n\s+runs-on:/
  end

  test "closure and live workflows agree on exact generation identities and fail closed on mismatch" do
    rehearsal = File.read!(@rehearsal_path)
    live = File.read!(@live_path)

    assert rehearsal =~ "EXPECTED_PRODUCTION_HEAD: \"20260914175320\""
    assert live =~ "EXPECTED_PRODUCTION_HEAD: \"20260914175320\""

    assert rehearsal =~ "EXPECTED_REPOSITORY_HEAD: \"20260915120000\""
    assert live =~ "EXPECTED_REPOSITORY_HEAD: \"20260915120000\""

    assert rehearsal =~ "EXPECTED_MIGRATIONS_TREE: \"#{@migration_tree}\""
    assert live =~ "EXPECTED_MIGRATIONS_TREE: \"#{@migration_tree}\""

    assert rehearsal =~ "expected 32 application tables after upgrade"
    assert live =~ "expected 32 application tables after production migration"

    assert rehearsal =~ "test \"$migration_tree\" = \"$EXPECTED_MIGRATIONS_TREE\""
    assert rehearsal =~ "test \"$repo_latest\" = \"$EXPECTED_REPOSITORY_HEAD\""
    assert live =~ "test \"$migration_tree\" = \"$EXPECTED_MIGRATIONS_TREE\""
    assert live =~ "test \"$repo_latest\" = \"$EXPECTED_REPOSITORY_HEAD\""
    assert live =~ "test \"$actual\" = \"$EXPECTED_PRODUCTION_HEAD\""

    assert rehearsal =~
             "test \"$(git rev-parse HEAD:priv/repo/migrations)\" = \"$EXPECTED_MIGRATIONS_TREE\""

    assert live =~
             "test \"$(git rev-parse HEAD:priv/repo/migrations)\" = \"$EXPECTED_MIGRATIONS_TREE\""

    assert rehearsal =~ "expected 30 application tables at baseline"
    assert rehearsal =~ "baseline application tables without RLS"
    assert rehearsal =~ "retains public schema authority at baseline"
    assert rehearsal =~ "Data API table grants exist at baseline"
    assert rehearsal =~ "application tables without RLS after upgrade"
    assert rehearsal =~ "retains public schema authority"
    assert rehearsal =~ "Data API table grants remain after upgrade"
    assert live =~ "application tables without RLS after production migration"
    assert live =~ "retains public schema authority"
    assert live =~ "Data API table grants remain after production migration"
  end
end
