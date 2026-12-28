defmodule StrangertalksNew.ConversationIcebreakerTest do
  use StrangertalksNew.DataCase, async: false

  alias StrangertalksNew.ConversationLifecycle.ConversationServer
  alias StrangertalksNew.IcebreakerCatalog

  setup do
    fixture = conversation_fixture(nil)

    pid =
      start_supervised!(
        {ConversationServer, %{conversation_id: fixture.conversation.conversation_id}}
      )

    Map.put(fixture, :pid, pid)
  end

  test "new conversations open clean in English with no forced icebreaker", context do
    assert {:ok, state} = ConversationServer.inspect_state(context.conversation.conversation_id)
    assert state.icebreaker == :retired

    assert {:ok, joined} =
             ConversationServer.sync_and_register_channel(
               context.conversation.conversation_id,
               context.participant_a,
               self(),
               nil,
               0
             )

    assert joined.icebreaker == %{status: "retired"}
  end

  test "optional filler catalog is English-only and rejects unknown identities" do
    assert IcebreakerCatalog.languages() == ["en"]
    assert IcebreakerCatalog.identities("te") == []
    assert IcebreakerCatalog.identities("hi") == []
    assert IcebreakerCatalog.identity_for("any-id") == nil
    assert {:error, :unknown_identity} = IcebreakerCatalog.fetch("<script>alert(1)</script>")

    identities = IcebreakerCatalog.identities()
    assert identities != []

    assert Enum.all?(identities, fn id ->
             match?(
               {:ok, %{language: "en", text: text}} when is_binary(text),
               IcebreakerCatalog.fetch(id)
             )
           end)
  end

  defp conversation_fixture(language) do
    {:ok, participant_a} = StrangertalksNew.Participants.create_participant(%{})
    {:ok, participant_b} = StrangertalksNew.Participants.create_participant(%{})
    now = DateTime.utc_now()

    {:ok, match} =
      StrangertalksNew.Matches.create_match(%{
        created_at: now,
        door_type: :JUST_TALK,
        match_status: :CREATED,
        match_strategy: :COMPATIBILITY,
        participant_a_id: participant_a.participant_id,
        participant_b_id: participant_b.participant_id,
        conversation_language: language,
        compatibility_score: Decimal.new("1.0"),
        queue_entry_time: now,
        match_found_time: now,
        queue_duration_seconds: 0,
        conversation_duration_seconds: 0,
        conversation_started: false,
        conversation_completed: false,
        memory_created: false,
        relationship_created: false,
        reconnected_later: false,
        report_generated: false,
        block_generated: false,
        safety_review_required: false,
        learning_processed: false
      })

    {:ok, conversation} =
      StrangertalksNew.Conversations.create_conversation(%{
        created_at: now,
        match_id: match.match_id,
        participant_a_id: participant_a.participant_id,
        participant_b_id: participant_b.participant_id,
        conversation_status: :PENDING,
        door_type: :JUST_TALK,
        message_count: 0,
        voice_note_count: 0,
        bridge_shown: false,
        bridge_used: false,
        bridge_ignored: false,
        conversation_completed: false,
        memory_created: false,
        relationship_created: false,
        reconnected_later: false,
        memory_count: 0,
        relationship_created_at_end: false,
        report_count: 0,
        block_count: 0,
        safety_flagged: false,
        learning_processed: false,
        duration_seconds: 0
      })

    %{
      match: match,
      conversation: conversation,
      participant_a: participant_a.participant_id,
      participant_b: participant_b.participant_id
    }
  end
end
