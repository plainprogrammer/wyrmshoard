import { Controller } from "@hotwired/stimulus"
import { sayFailure, unanswered } from "scanner/answers"

// Holds a reading's add buttons while one of its adds is in flight, so one reading adds one copy (spec 009 AC-1.4). The answer
// clears the reading when the add goes through; a refusal hands the buttons back. An add that fails on the network or the server
// keeps the reading and says so, and its button is the retry: the same reading key makes a retry safe (AC-1.5, Error Scenarios).
// One refused with a client error that isn't the app's stream (a forgery token that no longer matches) keeps the reading too,
// but asks for a reload, since the page's token would be refused again (#612). "Scan again", a photo or "All printings" can
// take the button off the page while its answer is on the way, and Turbo then dispatches on the document element, so the
// answer is listened for on the document and known by its address. A refused retry doesn't say the card wasn't added once
// an earlier try for the same reading may have saved it: a rescan has a new key, which would add a second copy.
// The selection frame's links ("All printings", "Show 20 more") that fail say so (`sayFailure`) and leave the row as it was
// (spec 088 AC-3.11); `remember` notes which link was used, since a failed frame request does not say.
const ADD_FAILED = "That card wasn't added. Check your connection, then tap its add button again."
const ADD_REFUSED = "That card wasn't added. Reload the page, then scan it again."
const ADD_UNSURE = "That card may not have been added. Check your list before you scan it again."
const ADD_REFUSED_UNSURE = "That card may not have been added. Reload the page, then check your list before you scan it again."
const ADD_PATH = "/scanner/sitting/entries"
const PRINTINGS_FAILED = "The card's printings couldn't be loaded. Tap “All printings” again."
const SIGN_IN_PATH = "/session/new"
const ADD = ".c-scanpane__add"

export default class extends Controller {
  lock({ target }) {
    if (!target.matches(ADD)) return
    this.sentKey = target.querySelector("input[name='entry[reading_key]']").value
    this.buttons.forEach((button) => { button.disabled = true })
  }

  // success is undefined when Turbo cancelled this submission for a newer one, which is still in flight: keep the lock.
  // A wrong page at 200 counts as a success to Turbo, so what came back is looked at too.
  unlock({ target, detail: { success, fetchResponse } }) {
    if (!target.matches(ADD)) return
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
    if (this.isAdd(event.target, fetchResponse.response.url)) {
      const failure = unanswered(fetchResponse)
      if (!failure) return
      event.preventDefault()
      this.addFailed(failure, event.target)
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

  // A request that got no answer: an add's, or the selection frame's.
  errored({ target, detail: { request } }) {
    if (this.isAdd(target, request?.url)) this.addFailed("unknown", target)
    else if (target.id === "scanner_selection") this.printingsFailed()
  }

  isAdd(target, url) {
    return Boolean(target.matches?.(ADD)) || (target === document.documentElement && String(url).endsWith(ADD_PATH))
  }

  // `target` is the add's form, or the document element once the form is gone, when there is no button left to tap again.
  addFailed(failure, target) {
    const maySaved = this.unsureKey === this.sentKey
    if (failure === "unknown") {
      this.unsureKey = this.sentKey
      sayFailure(target.matches?.(ADD) ? ADD_FAILED : ADD_UNSURE)
    } else {
      sayFailure(maySaved ? ADD_REFUSED_UNSURE : ADD_REFUSED)
    }
  }

  printingsFailed() {
    sayFailure(this.failureMessage || PRINTINGS_FAILED)?.setAttribute("data-printings-failed", "")
  }

  // A retry that loads: the "couldn't be loaded" alert is stale, and only that one (an add's failure alert stays until it is
  // answered). The frame event bubbles from the frame, so the action sits on `#scanner_result`.
  printingsLoaded({ target }) {
    if (target.id === "scanner_selection") document.querySelectorAll("#status [data-printings-failed]").forEach((alert) => alert.remove())
  }

  get buttons() {
    return this.element.querySelectorAll(`${ADD} button`)
  }
}
