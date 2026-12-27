// Package rules (plan_required / limit_exceeded / vehicle_read_only) come back from the API as
// 403 with a machine-readable `code`. Any client call that sees one announces it here so the app
// shell can show a single upgrade prompt, wherever in the app the user hit the rule.

const GATE_CODES = new Set(['plan_required', 'limit_exceeded', 'vehicle_read_only'])

export function announcePlanGate(data) {
  if (typeof window === 'undefined' || !data || !GATE_CODES.has(data.code)) return
  window.dispatchEvent(new CustomEvent('fm:plan-gate', { detail: data }))
}

/** Look at a 403 response without consuming it. */
export function announceFromResponse(response) {
  if (response?.status === 403) {
    response.clone().json().then(announcePlanGate).catch(() => {})
  }
  return response
}

export function goToBilling() {
  if (typeof window !== 'undefined') window.dispatchEvent(new CustomEvent('fm:goto-billing'))
}
