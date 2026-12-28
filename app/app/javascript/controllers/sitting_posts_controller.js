import { Controller } from "@hotwired/stimulus"
import { sayFailure, unanswered } from "scanner/answers"

// Says when the sitting's "Set" or an Undo of an add wasn't answered (#612). Both are Turbo form submissions, and left
// alone Turbo reloads the page for an error page at 422, replaces the scanner with a server's error page, or says nothing
// when the request fails. The page stays, so the reading does, and the sentence is said where the collector is when the
// answer arrives (`sayFailure`). Nothing is sent again: the collector reloads or taps again. A refused request (4xx) saved
// nothing; after any other failure the server may have, so the sentence doesn't say it didn't. An add's failures are
// `scanner-reading`'s.
const SENTENCES = {
  set: {
    refused: "That wasn't set. Reload the page and set it again.",
    unknown: "That may not have been set. Reload the page to check."
  },
  undo: {
    refused: "That add wasn't undone. Reload the page and try again.",
    unknown: "That add may not have been undone. Reload the page to check."
  }
}

export default class extends Controller {
  inspect(event) {
    const failure = this.kindOf(event.target) && unanswered(event.detail.fetchResponse)
    if (!failure) return
    event.preventDefault()
    this.say(event.target, failure)
  }

  errored({ target }) {
    if (this.kindOf(target)) this.say(target, "unknown")
  }

  // Turbo disables the button while the request is out, which drops its focus. An answered one gets it back from the
  // redraw (`sitting-focus`), so a failed one gets it back here.
  refocus({ target, detail: { formSubmission: { submitter } } }) {
    if (target !== this.failedForm) return
    this.failedForm = null
    if (submitter && [ null, document.body, submitter.closest("dialog") ].includes(document.activeElement)) submitter.focus()
  }

  // "set" or "undo" for the forms this answers for, else null: the events bubble up from every form and frame on the page.
  kindOf(form) {
    if (form.id === "scanner_sitting_form") return "set"
    return form.dataset?.scannerEvent === "undo" ? "undo" : null
  }

  say(form, failure) {
    this.failedForm = form
    sayFailure(SENTENCES[this.kindOf(form)][failure], form)
  }
}
