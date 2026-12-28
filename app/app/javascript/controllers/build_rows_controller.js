import { Controller } from "@hotwired/stimulus"

// The rows of a deck's build page (spec 173 AC-2.16, AC-2.17, AC-6.2). An action redraws the page, so the button that was
// pressed may be gone and another row lies where it was. This puts focus back, holds back a second tap that was meant for
// the row that left, and lets a held key act once. Without script only those are lost: every button is a form.
//
// Listens on the document: the foot bar, with Undo, is outside `<main>`, and Turbo announces its events there.
const BUTTON = "[data-build-button]"

// Kept outside the controller, which a refused first action replaces along with the body, before the render is announced.
let pressed = null // where the press being answered was made
let last = null // the last row action's place, where an Undo puts focus back
let held = { until: 0, row: null }

export default class extends Controller {
  static values = { guard: Number }

  connect() {
    this.listeners = [
      [ "turbo:submit-start", (event) => this.remember(event), false ],
      [ "turbo:submit-end", (event) => this.forget(event), false ],
      [ "turbo:render", () => this.restore(), false ],
      [ "click", (event) => this.hold(event), true ],
      [ "keydown", (event) => this.once(event), true ]
    ]
    this.listeners.forEach((listener) => document.addEventListener(...listener))
  }

  disconnect() {
    this.listeners.forEach((listener) => document.removeEventListener(...listener))
  }

  remember(event) {
    const button = event.detail.formSubmission.submitter
    if (!button?.matches(BUTTON)) return

    const row = button.closest(".c-buildrow")
    if (row) {
      last = this.place(row, button.dataset.buildButton)
      pressed = { ...last, acted: row.id }
    } else {
      // Undo is on no row: back to the one last acted on, else the first row of the zone on screen.
      const first = document.querySelector(".c-buildzone.is-current .c-buildrow")
      const back = last?.path === location.pathname ? last : first && this.place(first, "cut")
      pressed = back ? { ...back, acted: null } : null
    }
    if (pressed) pressed.submission = event.detail.formSubmission
  }

  // Where a press was: the button's kind, its row, and the zone's rows in the order they stood.
  place(row, button) {
    const zone = row.closest(".c-buildzone")
    const rows = [ ...zone.querySelectorAll(".c-buildrow") ].map((other) => other.id)
    return { button, row: row.id, rows, zone: zone.id, path: location.pathname }
  }

  // A send that got no answer draws nothing, so there is nothing to put back. The one a later press cancelled ends this way
  // too, after that press was remembered, so only the remembered send counts.
  forget(event) {
    if (!event.detail.fetchResponse && pressed?.submission === event.detail.formSubmission) pressed = null
  }

  restore() {
    const press = pressed
    pressed = null
    if (press?.path !== location.pathname) return

    held = { until: performance.now() + this.guardValue, row: press.acted }
    const refusal = document.querySelector("#status .c-status__message--alert")
    // A refusal keeps the scroll position, so it is brought into view, and focus then must not scroll away from it.
    this.target(press)?.focus({ preventScroll: Boolean(refusal) })
    refusal?.scrollIntoView({ block: "center" })
  }

  // The same button of the same row, else of the next row that has it, else of the nearest one before, else the zone's
  // empty sentence, else Undo (spec 173 AC-6.2, decision 11).
  target({ button, row, rows, zone }) {
    const at = rows.indexOf(row)
    const nearest = [ row, ...rows.slice(at + 1), ...rows.slice(0, at).reverse() ]
    const found = nearest.map((id) => document.getElementById(id)?.querySelector(`[data-build-button="${button}"]:not([disabled])`))
    return found.find(Boolean) ||
      document.getElementById(zone)?.querySelector(".c-zone__empty") ||
      document.querySelector('[data-build-button="undo"]')
  }

  // A pointer or touch press on another row, or on Undo, just after the rows moved (AC-2.16). A keyboard's click has no
  // detail and is never held back.
  hold(event) {
    if (event.detail === 0 || performance.now() >= held.until) return

    const button = event.target.closest?.(BUTTON)
    if (!button || (held.row && button.closest(".c-buildrow")?.id === held.row)) return

    event.preventDefault()
    event.stopPropagation()
  }

  // A held Enter or Space repeats, and focus moves to the next row after an action (AC-2.17). Other keys keep repeating, so
  // that a held Tab or arrow still moves.
  once(event) {
    if (event.repeat && (event.key === "Enter" || event.key === " ") && event.target.closest?.(BUTTON)) event.preventDefault()
  }
}
