import "./arrival_first_minute.mjs"
import "./secondary_flow.mjs"
import {DOORS} from "./conversation_catalog.mjs"

export {DOORS}

export function backendDoorFor(label) {
  return DOORS.find((door) => door.label === label)?.value ?? null
}

export function doorLabelForBackend(value) {
  return DOORS.find((door) => door.value === value)?.label ?? null
}

export function queuePayloadFor(label, options = {}) {
  const door_type = backendDoorFor(label)
  if (!door_type) return null

  const payload = {door_type}
  if (typeof options.moodTag === "string" && options.moodTag.trim()) {
    payload.mood_tag = options.moodTag.trim()
  }
  if (typeof options.opener === "string" && options.opener.trim()) {
    payload.opener = options.opener.trim()
  }
  return payload
}
