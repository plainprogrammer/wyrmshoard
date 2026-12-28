// What a scanner form got back when it isn't an answer to show (#612, as #609 for a reading): "refused" for a client
// error, where nothing was saved (a forgery token that no longer matches answers Rails' error page at 422); "unknown"
// for anything else that isn't the app's Turbo Stream, where the server may have saved before it failed. Null for the
// app's stream, at any status, and for a redirect that succeeded (an ended session's sign-in page, which Turbo visits).
export function unanswered(fetchResponse) {
  if (fetchResponse.contentType?.startsWith("text/vnd.turbo-stream.html")) return null
  if (fetchResponse.redirected && fetchResponse.succeeded) return null
  return fetchResponse.clientError ? "refused" : "unknown"
}

// Says a failure's sentence where it can be seen and heard when it arrives, which may not be where the tap was: in the
// open sheet (a modal makes the rest of the page inert), else in the pane while a result shows, else on the after-add line
// over the camera. A child of the pane marked `data-pane-keep` (measurement mode's note) stays. On the line, a button left
// by another add goes, since its visible "Undo" would read as belonging to the sentence; the button of `form`, the one that
// failed, stays. Returns the paragraph in a region, or nothing on the line.
export function sayFailure(sentence, form = null) {
  const sheet = document.querySelector("dialog[open] [data-sheet-status]")
  const region = sheet || document.querySelector(".c-scan--result #status")
  if (!region) {
    document.getElementById("scanner_added_text").textContent = sentence
    const action = document.getElementById("scanner_added_action")
    if (!action.contains(form)) action.replaceChildren()
    return null
  }
  const paragraph = Object.assign(document.createElement("p"), { className: "c-status__message c-status__message--alert", textContent: sentence })
  region.replaceChildren(...[ ...region.children ].filter((child) => child.hasAttribute("data-pane-keep")), paragraph)
  return paragraph
}
