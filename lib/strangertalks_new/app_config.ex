defmodule StrangertalksNew.AppConfig do
  @moduledoc """
  Single place to tweak StrangerTalks settings in plain English.
  Edit values here to change mood tags, optional filler prompts, shield rules,
  timers, trust weights, or feature switches without touching core chat code.
  """

  # Default plain-English settings (optionally overridable via :app_config env).
  def settings do
    defaults = %{
      # --- Feature switches (set any to false to turn it off cleanly) ---
      features: %{
        # Keep false: no active ads in the app.
        ads_enabled: false,
        mood_tags_enabled: true,
        optional_opener_enabled: true,
        stuck_filler_enabled: true,
        pre_send_shield_enabled: true,
        silent_trust_enabled: true,
        reconnect_code_enabled: true
      },

      # --- Mood tags shown above the Four Doors (one lively shared pool) ---
      mood_tags: [
        %{id: "just_talking", label: "Just talking"},
        %{id: "need_to_vent", label: "Need to vent"},
        %{id: "late_night", label: "Late-night thoughts"},
        %{id: "hot_takes", label: "Hot takes"},
        %{id: "curious", label: "Curious"}
      ],

      # Maximum length of the optional 1-line opener before matching.
      opener_max_chars: 140,

      # --- Optional private filler lines for the quiet "Stuck?" button ---
      # Shown ONLY to the person who clicks "Stuck?", never forced on open.
      stuck_fillers: [
        "What's been taking up most of your headspace today?",
        "Any small win or mild annoyance from this week?",
        "What's something you've changed your mind about recently?",
        "If tonight had a soundtrack, what song would be playing?",
        "What's a weirdly specific hill you'll gladly die on?",
        "Are you more of a 'plan everything' or 'figure it out live' person?"
      ],

      # --- Matching timers & soft pool weights ---
      # Everyone stays in one pool; these numbers gently nudge better pairings.
      matching: %{
        # Wait time (ms) before matching widens across approved Doors.
        scarcity_wait_ms: 15_000,
        # Soft boost when both people picked the same mood tag.
        mood_match_bonus: 20,
        # Soft boost when both people are in a similar trust band.
        trust_match_bonus: 15
      },

      # --- Zero-cost pre-send shield (blocks before broadcast, stores nothing) ---
      shield: %{
        block_links: true,
        block_spam: true,
        block_slurs: true,
        max_repeated_chars: 8,
        max_repeated_words: 5,
        # Plain list checked case-insensitively on word boundaries so normal
        # words aren't falsely caught. Edit freely anytime.
        blocked_terms: [
          "nigger",
          "nigga",
          "faggot",
          "retard",
          "kike",
          "chink"
        ],
        # Blocked URL prefixes / common shorteners to stop drive-by spam links.
        link_domains: [
          "http://",
          "https://",
          "www.",
          "bit.ly/",
          "tinyurl.com/",
          "t.me/",
          "discord.gg/",
          "linktr.ee/"
        ],
        prompts: %{
          link: "Links aren't allowed here — try describing it in your own words.",
          spam: "That looks a bit repetitive — try sending a shorter, clearer message.",
          slur: "Let's keep it respectful. Edit that message before sending."
        }
      },

      # --- Silent, non-content trust score weights (server-side only) ---
      # Tracks only behavioral outcomes (never message text).
      trust: %{
        default_score: 100,
        min_score: 0,
        max_score: 200,
        # Band width used when gently pairing similar-trust participants.
        bucket_width: 25,
        # Leaving faster than this counts as an instant skip, not a completed chat.
        instant_skip_seconds: 20,
        weights: %{
          completed_chat: 4,
          instant_skip: -5,
          rate_limit_trip: -3,
          blocked_or_reported: -15
        }
      },

      # --- Mutual 24-hour reconnect code settings ---
      reconnect: %{
        # 24 hours in seconds.
        code_ttl_seconds: 86_400,
        # Human-friendly length (displayed as XXXX-XXXX).
        code_length: 8
      }
    }

    Application.get_env(:strangertalks_new, :app_config, defaults)
  end

  def enabled?(flag) when is_atom(flag), do: get_in(settings(), [:features, flag]) == true
  def mood_tags, do: settings().mood_tags
  def mood_tag_ids, do: Enum.map(mood_tags(), & &1.id)
  def opener_max_chars, do: settings().opener_max_chars
  def stuck_fillers, do: settings().stuck_fillers
  def matching, do: settings().matching
  def shield, do: settings().shield
  def trust, do: settings().trust
  def reconnect, do: settings().reconnect

  def random_filler do
    case stuck_fillers() do
      [] -> nil
      fillers -> Enum.random(fillers)
    end
  end

  @doc """
  Safe, non-secret settings sent to the browser so editing AppConfig updates
  both the backend and UI automatically.
  """
  def public_settings do
    s = settings()

    %{
      features: s.features,
      mood_tags: s.mood_tags,
      opener_max_chars: s.opener_max_chars,
      stuck_fillers: s.stuck_fillers,
      reconnect_code_ttl_seconds: s.reconnect.code_ttl_seconds
    }
  end
end
