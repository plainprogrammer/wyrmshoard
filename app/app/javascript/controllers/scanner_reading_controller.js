import { Controller } from "@hotwired/stimulus"
import { statusMessage, unanswered } from "scanner/answers"

// Holds a reading's add buttons while one of its adds is in flight, so one reading adds one copy (spec 009 AC-1.4). The answer
// clears the reading when the add goes through; a refusal hands the buttons back. An add that fails on the network or the server
// keeps the reading and says so, and its button is the retry: the same reading key makes a retry safe (AC-1.5, Error Scenarios).
// One refused with a client error that isn't the app's stream (a forgery token that no longer matches) keeps the reading too,
// but asks for a reload, since the page's token would be refused again (#612).
// The selection frame's links ("All printings", "Show 20 more") that fail say so in the pane's region and leave the row as it was
// (spec 088 AC-3.11); `remember` notes which link was used, since a failed frame request does not say.
const ADD_FAILED = "That card wasn't added. Check your connection, then tap its add button again."
const ADD_REFUSED = "That card wasn't added. Reload the page, then scan it again."
const PRINTINGS_FAILED = "The card's printings couldn't be loaded. Tap “All printings” again."
const SIGN_IN_PATH = "/session/new"
const ADD = ".c-scanpane__add"

export default class extends Controller {
  lock({ target }) {
    if (target.matches(ADD)) this.buttons.forEach((button) => { button.disabled = true })
  }

  // success is undefined when Turbo cancelled this submission for a newer one, which is still in flight: keep the lock.
  // A wrong page at 200 counts as a success to Turbo, so what came back is looked at too.
  unlock({ target, detail: { success, error, fetchResponse } }) {
    if (!target.matches(ADD)) return
    if (error) this.announce(ADD_FAILED, { alert: true })
    if (success === false || (fetchResponse && unanswered(fetchResponse))) this.buttons.forEach((button) => { button.disabled = false })
  }

  // The link the collector used, so a failure can name its button.
  remember({ currentTarget }) {
    this.failureMessage = currentTarget.dataset.failureMessage
  }

  // An error page would otherwise reload the scanner (at 422) or replace it, camera and all (a server's); for the selection
  // frame, a server error whose body isn't HTML would leave the frame silently unchanged.
  inspect(event) {
    const { fetchResponse } = event.detail
    if (event.target.matches?.(ADD)) {
      const failure = unanswered(fetchResponse)
      if (!failure) return
      event.preventDefault()
      this.announce(failure === "refused" ? ADD_REFUSED : ADD_FAILED, { alert: true })
    } else if (event.target.id === "scanner_selection" && fetchResponse.serverError) {
      event.preventDefault()
      this.printingsFailed()
    }
  }

  // An ended session answers the selection frame with the sign-in page, which has no frame: show it, as an add would.
  printingsMissing(event) {
    if (event.target.id !== "scanner_selection") return
    const { response, visit } = event.detail
    event.preventDefault()
    if (response.redirected && new URL(response.url).pathname === SIGN_IN_PATH) visit(response)
    else this.printingsFailed()
  }

  printingsErrored({ target }) {
    if (target.id === "scanner_selection") this.printingsFailed()
  }

  printingsFailed() {
    this.announce(this.failureMessage || PRINTINGS_FAILED, { alert: true, printings: true })
  }

  // A retry that loads: the "couldn't be loaded" alert is stale, and only that one (an add's failure alert stays until it is
  // answered). The frame event bubbles from the frame, so the action sits on `#scanner_result`.
  printingsLoaded({ target }) {
    if (target.id === "scanner_selection") document.querySelectorAll("#status [data-printings-failed]").forEach((alert) => alert.remove())
  }

  // Replaces the region's sentence, but not a child marked `data-pane-keep` (measurement mode's "capture wasn't stored" note),
  // as `card-reader#paneSay` does.
  announce(text, { alert = false, printings = false } = {}) {
    const region = document.getElementById("status")
    if (!region) return
    const kept = [ ...region.children ].filter((child) => child.hasAttribute("data-pane-keep"))
    const paragraph = statusMessage(text, { alert })
    if (printings) paragraph.setAttribute("data-printings-failed", "")
    region.replaceChildren(...kept, paragraph)
  }

  get buttons() {
    return this.element.querySelectorAll(`${ADD} button`)
  }
}
