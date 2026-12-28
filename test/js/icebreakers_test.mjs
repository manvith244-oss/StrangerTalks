import assert from "node:assert/strict"
import {readFile} from "node:fs/promises"
import test from "node:test"

import {
  ICEBREAKER_CATALOG, applyIcebreakerSnapshot, approvedIcebreaker,
  initialIcebreakerState, randomStuckFiller, visibleIcebreaker
} from "../../priv/static/assets/icebreakers.mjs"

const HTML_PATH = "priv/static/index.html"
const SERVER_PATH = "lib/strangertalks_new/conversation_lifecycle/conversation_server.ex"
const CATALOG_PATH = "lib/strangertalks_new/icebreaker_catalog.ex"
const APP_CONFIG_PATH = "lib/strangertalks_new/app_config.ex"

test("optional filler catalog is English-only and synced with AppConfig", async () => {
  assert.ok(ICEBREAKER_CATALOG.length >= 1)
  assert.deepEqual([...new Set(ICEBREAKER_CATALOG.map(({language}) => language))], ["en"])
  assert.equal(approvedIcebreaker("<script>alert(1)</script>"), null)

  const appConfig = await readFile(APP_CONFIG_PATH, "utf8")
  for (const {text} of ICEBREAKER_CATALOG) {
    assert.ok(appConfig.includes(text), `Missing filler in AppConfig: ${text}`)
  }
  assert.match(appConfig, /ads_enabled:\s*false/)

  const catalog = await readFile(CATALOG_PATH, "utf8")
  assert.match(catalog, /def languages, do: \["en"\]/)
  assert.match(catalog, /def identity_for\(_conversation_id\), do: nil/)
})

test("conversations open clean with retired state and no forced banner", async () => {
  const initial = initialIcebreakerState()
  assert.equal(initial.canonicalStatus, "retired")
  assert.equal(visibleIcebreaker(initial), null)
  assert.equal(visibleIcebreaker(applyIcebreakerSnapshot(initial, {status: "retired"})), null)

  const server = await readFile(SERVER_PATH, "utf8")
  assert.match(server, /defp initial_icebreaker\(_conversation_id, _started\), do: :retired/)
})

test("randomStuckFiller returns a casual non-empty English line", () => {
  const line = randomStuckFiller()
  assert.equal(typeof line, "string")
  assert.ok(line.length > 0)
})

test("UI exposes quiet Stuck button, mood picker, shield notice, calm exit, and reconnect code", async () => {
  const html = await readFile(HTML_PATH, "utf8")
  assert.match(html, /id="stuck-btn"/)
  assert.match(html, /id="mood-picker"/)
  assert.match(html, /id="mood-opener"/)
  assert.match(html, /id="shield-notice"/)
  assert.match(html, /id="calm-exit-btn"[^>]*>Good talk, bye</)
  assert.match(html, /id="consent"[^>]*>Would talk again</)
  assert.match(html, /id="reconnect-code-panel"/)
  assert.match(html, /id="reconnect-redeem-form"/)
})
