import { Controller } from "@hotwired/stimulus"

// Moves the token from the fragment of an emailed link, a password reset's or an address confirmation's, into the form
// and takes it out of the address bar (spec 126 decision 4, spec 175 decision 4). A browser sends no fragment to a
// server, so the token can only get there this way. The link field
// is hidden while it holds a token and stays, for the link to be pasted into, when it is empty. The value goes in as it
// stands: the server tidies it.
export default class extends Controller {
  static targets = [ "field", "input" ]

  // What the server sent back in the field stays: it is the token of the submission it refused.
  connect() {
    const token = this.takeToken()
    if (token && !this.inputTarget.value) this.inputTarget.value = token
    this.hideFilledField()
  }

  // A link opened where this page already is changes only the fragment, which loads nothing. It is the newer link, so it
  // replaces what the field holds.
  retake() {
    const token = this.takeToken()
    if (token) this.inputTarget.value = token
    this.hideFilledField()
  }

  takeToken() {
    const { hash, pathname, search } = window.location
    // Turbo keeps what it needs to restore the page in the history entry's state, so that stays.
    if (hash) history.replaceState(history.state, "", pathname + search)
    return hash.split("#token=")[1]
  }

  hideFilledField() {
    this.fieldTarget.hidden = this.inputTarget.value !== ""
  }
}
