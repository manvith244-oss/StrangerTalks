// Optional English-only filler lines for the quiet "Stuck?" corner button.
// Chats always open clean — nothing is ever forced on conversation open.
// Runtime values can also be loaded from GET /api/config/public (AppConfig).
export const ICEBREAKER_CATALOG = Object.freeze([
  Object.freeze({id: "en/filler-1", language: "en", text: "What's been taking up most of your headspace today?"}),
  Object.freeze({id: "en/filler-2", language: "en", text: "Any small win or mild annoyance from this week?"}),
  Object.freeze({id: "en/filler-3", language: "en", text: "What's something you've changed your mind about recently?"}),
  Object.freeze({id: "en/filler-4", language: "en", text: "If tonight had a soundtrack, what song would be playing?"}),
  Object.freeze({id: "en/filler-5", language: "en", text: "What's a weirdly specific hill you'll gladly die on?"}),
  Object.freeze({id: "en/filler-6", language: "en", text: "Are you more of a 'plan everything' or 'figure it out live' person?"})
])

const ICEBREAKER_BY_ID = new Map(ICEBREAKER_CATALOG.map((item) => [item.id, item]))

export function approvedIcebreaker(identity) {
  return typeof identity === "string" ? ICEBREAKER_BY_ID.get(identity) || null : null
}

// Default state is retired so chats open clean with no forced banner.
export function initialIcebreakerState() {
  return {canonicalStatus: "retired", identity: null, localDismissed: false}
}

export function applyIcebreakerSnapshot(state, snapshot) {
  const current = state || initialIcebreakerState()
  if (snapshot?.status === "retired") {
    return {canonicalStatus: "retired", identity: null, localDismissed: current.localDismissed}
  }
  const approved = snapshot?.status === "active" ? approvedIcebreaker(snapshot.identity) : null
  if (!approved) {
    return {canonicalStatus: "retired", identity: null, localDismissed: current.localDismissed}
  }
  return {canonicalStatus: "active", identity: approved.id, localDismissed: current.localDismissed}
}

export function dismissIcebreaker(state) {
  const current = state || initialIcebreakerState()
  if (current.canonicalStatus !== "active" || current.localDismissed) return current
  return {...current, localDismissed: true}
}

export function resetIcebreakerState() {
  return initialIcebreakerState()
}

export function visibleIcebreaker(state) {
  if (state?.canonicalStatus !== "active" || state.localDismissed) return null
  return approvedIcebreaker(state.identity)
}

export function randomStuckFiller(pool = ICEBREAKER_CATALOG) {
  const items = Array.isArray(pool) && pool.length ? pool : ICEBREAKER_CATALOG
  const pick = items[Math.floor(Math.random() * items.length)]
  return typeof pick === "string" ? pick : pick?.text || ""
}
