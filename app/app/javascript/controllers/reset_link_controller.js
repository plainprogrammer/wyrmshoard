import { Controller } from "@hotwired/stimulus"

// Moves the token from a password reset link's fragment into the form and takes it out of the address bar (spec 126
// decision 4). A browser sends no fragment to a server, so the token can only get there this way. The "Reset link" field
// is hidden while it holds a token and stays, for the link to be pasted into, when it is empty. The value goes in as it
// stands: the server tidies it.
export default class extends Controller {
  static targets = [ "field", "input" ]

  connect() {
    const { hash, pathname, search } = window.location
    const token = hash.split("#token=")[1]

    if (token && !this.inputTarget.value) this.inputTarget.value = token
    // Turbo keeps what it needs to restore the page in the history entry's state, so that stays.
    if (hash) history.replaceState(history.state, "", pathname + search)
    this.fieldTarget.hidden = this.inputTarget.value !== ""
  }
}
