// What a scanner form got back when it isn't an answer to show (#612, as #609 for a reading): "refused" for a client
// error, where nothing was saved (a forgery token that no longer matches answers Rails' error page at 422); "unknown"
// for anything else that isn't the app's Turbo Stream, where the server may have saved before it failed. Null for the
// app's stream, at any status, and for a redirect that succeeded (an ended session's sign-in page, which Turbo visits).
export function unanswered(fetchResponse) {
  if (fetchResponse.contentType?.startsWith("text/vnd.turbo-stream.html")) return null
  if (fetchResponse.redirected && fetchResponse.succeeded) return null
  return fetchResponse.clientError ? "refused" : "unknown"
}

// A sentence as a live region holds it.
export function statusMessage(text, { alert = false } = {}) {
  return Object.assign(document.createElement("p"), { className: `c-status__message${alert ? " c-status__message--alert" : ""}`, textContent: text })
}
