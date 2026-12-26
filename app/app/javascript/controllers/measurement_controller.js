import { Controller } from "@hotwired/stimulus"
import { Turbo } from "@hotwired/turbo-rails"

// Measurement mode (spec 007 Story 5, development only): stores each capture's text, strip images, reading key, outline and
// detector timings (and spec 011's art and readiness timings) against a manifest row. A capture counts only once stored. For
// spec 009's live sitting it also records what the collector did with each reading (AC-9.2): adds with the candidate's rank,
// Undo, and opening a copy's details. The add and Undo requests themselves never carry a rank. With keepFrames (spec 010
// Story 3) a live capture also stores its full frame and the guide rect, in the same request.
//
// The row is the target (spec 157): the top bar names it, and it is fixed at the shutter (a tap on "Capture" or a picked
// photo), not when the reading ends. It is the choice, when one stands, else the default: the first pending row with no
// unanswered store that this page hasn't stored. A choice is a row picked in the sheet's select or armed by Retake; it is
// spent when a capture taken after it starts its store (one made during a reading stands, as does one whose reading fails),
// and a Skip drops it. Stores are sent one at a time, in shutter order, and the latest failed one is held for "Store again".
// The server redraws the panel, the top bar's button and Retake; each is re-filled as it connects.
const notStored = (file) => `The capture of ${file} wasn't stored, so it doesn't count yet. Store it again.`
const STORE_TIMEOUT_MS = 60000 // a request that hangs would hold every later store back; it ends as a failed one
const NO_CARD = "No card is chosen, so this capture wasn't stored. Choose one in Measured run."

export default class extends Controller {
  static targets = [ "row", "status", "retry", "next", "retake", "retakeFile" ]
  static values = { capturesUrl: String, eventsUrl: String, keepFrames: Boolean }

  initialize() {
    this.choice = null      // { file, shot }: picked in the select or armed by Retake
    this.aimed = null       // { file, shot }: the target at the last shutter
    this.shots = 0
    this.unanswered = []    // files of stores not yet ended, in shutter order
    this.stored = new Set() // files this page saw stored: never pending to it again
    this.lastRead = null
    this.latest = null      // the last row this page saw stored: newer than a redraw that crossed it
    this.held = null        // { file, body }: the latest failed store
    this.noteOwed = false
    this.queue = Promise.resolve()
  }

  connect() {
    this.busyObserver = new MutationObserver(() => this.readerChanged())
    this.busyObserver.observe(this.mainButton, { attributes: true, attributeFilter: [ "aria-busy" ] })
    this.refresh()
  }

  disconnect() {
    this.busyObserver.disconnect()
  }

  rowTargetConnected() { this.refresh() }
  nextTargetConnected() { this.refresh() }
  retakeTargetConnected() { this.refresh() }
  retryTargetConnected() { this.refresh() }

  // Capture phase: the target is read before the reader acts on the same tap or pick.
  shutter(event) {
    if (event.type === "click") {
      if (!event.target.closest?.("[data-scan-main]") || this.element.classList.contains("c-scan--result")) return
    } else if (!event.target.matches("[data-card-reader-target=picker]") || !event.target.files.length) return
    this.aimed = { file: this.rowTarget.value, shot: ++this.shots }
  }

  choose({ target }) { this.arm(target.value) }

  retake() { this.arm(this.retakeRow) }

  skip() {
    this.choice = null
    this.refresh()
  }

  arm(file) {
    this.choice = { file, shot: this.shots }
    this.refresh()
  }

  store({ detail }) {
    const { file, shot } = this.aimed || { file: this.rowTarget.value, shot: this.shots }
    if (this.choice && this.choice.shot < shot) this.choice = null // made during this reading, it stands
    if (!file) return this.refuse()
    this.held = null
    this.lastRead = file
    this.unanswered.push(file)
    this.refresh()
    this.send(file, this.body(file, detail))
  }

  retry() {
    if (!this.held) return
    const { file, body } = this.held
    this.held = null
    this.lastRead = file
    this.unanswered.push(file)
    this.refresh()
    this.send(file, body)
  }

  send(file, body) {
    this.queue = this.queue.then(() => this.post(file, body)).catch(() => {}) // one broken answer never stops the queue
  }

  async body(file, { nameText, collectorText, ms, key, outline, detectMs, warpMs, artMs, art, readyMs, strips, frame, sizes }) {
    const body = new FormData()
    body.append("capture[file]", file)
    body.append("capture[name_text]", nameText)
    body.append("capture[collector_text]", collectorText)
    body.append("capture[ms]", String(ms))
    body.append("capture[user_agent]", navigator.userAgent)
    body.append("capture[reading_key]", key || "")
    body.append("capture[outline]", outline || "")
    body.append("capture[detect_ms]", detectMs ?? "")
    body.append("capture[warp_ms]", warpMs ?? "")
    body.append("capture[art_ms]", artMs ?? "")
    body.append("capture[art_download_ms]", art?.downloadMs ?? "")
    body.append("capture[art_ready_ms]", art?.readyMs ?? "")
    body.append("capture[ready_ms]", readyMs ?? "")
    if (sizes) Object.entries({ video_width: sizes.videoWidth, video_height: sizes.videoHeight, stage_width: sizes.stageWidth, stage_height: sizes.stageHeight })
      .forEach(([ name, value ]) => body.append(`capture[${name}]`, value ?? ""))
    body.append("capture[name_strip]", await png(strips.name), "name.png")
    body.append("capture[collector_strip]", await png(strips.collector), "collector.png")
    if (this.keepFramesValue && frame) {
      body.append("capture[frame]", await png(frame.image), "frame.png")
      body.append("capture[guide]", JSON.stringify(frame.guide))
    }
    return body
  }

  async post(file, body) {
    try {
      const response = await fetch(this.capturesUrlValue, { method: "POST", body: await body, signal: AbortSignal.timeout(STORE_TIMEOUT_MS),
        headers: { Accept: "text/vnd.turbo-stream.html", "X-CSRF-Token": csrfToken() } })
      // Only the app's stream is an answer: an error page files nothing, whatever its status, so it is no refusal (spec 157 AC-3.5).
      const stream = response.headers.get("Content-Type")?.startsWith("text/vnd.turbo-stream.html")
      if (!stream || (!response.ok && response.status !== 422)) throw new Error(`HTTP ${response.status}`)
      const answer = await response.text()
      if (response.ok) {
        this.stored.add(file)
        this.latest = file
      }
      this.ended(file)
      Turbo.renderStreamMessage(answer)
    } catch {
      this.ended(file)
      this.held = { file, body }
      this.failed(file)
    }
    this.refresh()
  }

  ended(file) {
    const at = this.unanswered.indexOf(file)
    if (at >= 0) this.unanswered.splice(at, 1)
  }

  // The status line is hidden while a result shows (spec 082 decision 10), so the failure also shows in the pane's region.
  failed(file) {
    this.say(notStored(file))
    document.getElementById("status")?.replaceChildren(this.note(notStored(file)))
  }

  refuse() {
    this.say(NO_CARD)
    this.noteOwed = true
    this.refresh()
  }

  // The reading ended (or began): a note owed goes into a pane that is open, and never opens one.
  readerChanged() {
    if (!this.reading && this.noteOwed) {
      this.noteOwed = false
      if (this.element.classList.contains("c-scan--result")) document.getElementById("status")?.append(this.note(NO_CARD))
    }
    this.refresh()
  }

  say(text) {
    this.statusTarget.textContent = text
    this.statusTarget.hidden = false
  }

  note(text) {
    const note = Object.assign(document.createElement("p"), { className: "c-status__message c-status__message--alert", textContent: text })
    note.dataset.paneKeep = "" // the pane's later sentence ("Done…") must not replace it; Scan again clears it
    return note
  }

  // Puts the target and Retake's row into the select and the buttons as they are now, a redrawn one too.
  refresh() {
    if (!this.hasRowTarget) return
    const row = this.choice ? this.choice.file : this.defaultRow
    this.rowTarget.value = row
    if (this.hasNextTarget) this.nextTarget.textContent = row ? `Next: ${row}` : "All done"
    if (this.hasRetakeTarget && this.hasRetakeFileTarget) {
      const named = this.retakeRow
      this.retakeTarget.hidden = !named
      this.retakeTarget.disabled = this.reading
      this.retakeFileTarget.textContent = named
    }
    if (this.hasRetryTarget) this.retryTarget.hidden = !this.held
  }

  get defaultRow() {
    return [ ...this.rowTarget.options ].find((option) => option.dataset.status === "pending" &&
      !this.unanswered.includes(option.value) && !this.stored.has(option.value))?.value ?? ""
  }

  // The row of the capture last read while its store is unanswered, else the latest stored one, else "".
  get retakeRow() {
    return this.unanswered.includes(this.lastRead) ? this.lastRead : this.latest ?? this.retakeTarget.dataset.latest ?? ""
  }

  get mainButton() { return this.element.querySelector("[data-scan-main]") }

  get reading() { return this.mainButton?.getAttribute("aria-busy") === "true" }

  submitted({ target, detail: { success } }) {
    const kind = target.dataset?.scannerEvent
    if (!success || !kind) return
    const key = target.querySelector("input[name='entry[reading_key]']")?.value || target.dataset.readingKey
    this.event({ kind, rank: target.dataset.rank || "", reading_key: key || "" })
  }

  clicked({ target }) {
    const link = target.closest?.("a[data-scanner-event]")
    if (link) this.event({ kind: link.dataset.scannerEvent, rank: "", reading_key: link.dataset.readingKey || "" })
  }

  event(fields) {
    const body = new FormData()
    Object.entries(fields).forEach(([ name, value ]) => body.append(`event[${name}]`, value))
    fetch(this.eventsUrlValue, { method: "POST", body, keepalive: true, headers: { "X-CSRF-Token": csrfToken() } }).catch(() => {})
  }
}

function png(canvas) {
  return new Promise((resolve) => canvas.toBlob(resolve, "image/png"))
}

function csrfToken() {
  return document.querySelector("meta[name=csrf-token]")?.content
}
