defmodule StrangertalksNew.CalmEvolutionTest do
  use ExUnit.Case, async: true

  alias StrangertalksNew.{
    AppConfig,
    ConversationLanguages,
    IcebreakerCatalog,
    MoodIntent,
    PreSendShield,
    ReconnectCodes
  }

  test "central AppConfig disables ads and exposes safe public settings" do
    assert AppConfig.enabled?(:ads_enabled) == false
    assert AppConfig.enabled?(:pre_send_shield_enabled) == true
    assert length(AppConfig.mood_tags()) >= 5
    assert is_binary(AppConfig.random_filler())

    public = AppConfig.public_settings()
    assert public.features.ads_enabled == false
    refute Map.has_key?(public, :shield)
    refute Map.has_key?(public, :trust)
  end

  test "IcebreakerCatalog is English-only and never forces an opening card" do
    assert IcebreakerCatalog.languages() == ["en"]
    assert IcebreakerCatalog.identity_for("any-conversation-id") == nil
    assert IcebreakerCatalog.identities("te") == []
    assert IcebreakerCatalog.identities("hi") == []
    assert {:ok, "en"} = ConversationLanguages.normalize(nil)
    assert {:ok, "en"} = ConversationLanguages.normalize("en")
    assert {:error, :invalid_conversation_language} = ConversationLanguages.normalize("te")

    [first | _] = IcebreakerCatalog.identities()
    assert {:ok, %{language: "en", text: text}} = IcebreakerCatalog.fetch(first)
    assert is_binary(text) and text != ""
  end

  test "MoodIntent validates mood tag and shields optional 1-line opener" do
    assert {:ok, %{mood_tag: "late_night", opener: "Hey there"}} =
             MoodIntent.normalize(%{"mood_tag" => "late_night", "opener" => "Hey\nthere"})

    assert {:ok, %{mood_tag: nil, opener: nil}} = MoodIntent.normalize(%{})
    assert {:error, :invalid_mood_tag} = MoodIntent.normalize(%{"mood_tag" => "nonexistent"})

    assert {:error, {:shield_blocked, _prompt}} =
             MoodIntent.normalize(%{"opener" => "visit https://spam.example.com"})

    assert MoodIntent.match_bonus("curious", "curious") > 0
    assert MoodIntent.match_bonus("curious", "hot_takes") == 0
    assert MoodIntent.match_bonus(nil, "curious") == 0
    assert MoodIntent.to_vibe_vector("curious") == %{"mood_tag" => "curious"}
  end

  test "PreSendShield blocks links, slurs, and spam while allowing normal chat" do
    assert :ok = PreSendShield.check("Hey, how has your week been?")
    assert {:block, :link, _} = PreSendShield.check("check https://example.com")
    assert {:block, :link, _} = PreSendShield.check("join discord.gg/abc123")
    assert {:block, :spam, _} = PreSendShield.check("aaaaaaaaaaaaaaa")
    assert {:block, :spam, _} = PreSendShield.check("buy buy buy buy buy now")
  end

  test "ReconnectCodes formats, normalizes, and hashes cleanly without plaintext" do
    assert ReconnectCodes.format_code("ABCD2345") == "ABCD-2345"
    assert ReconnectCodes.normalize_code("abcd-2345") == "ABCD2345"
    hash = ReconnectCodes.hash_code("ABCD2345")
    assert byte_size(hash) == 64
    refute hash == "ABCD2345"
  end
end
