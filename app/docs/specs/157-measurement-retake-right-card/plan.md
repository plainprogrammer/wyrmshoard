# Implementation Plan: A measured capture is filed under the card the page named

**Goal:** measurement mode names the row the next capture goes to, fixes it at the shutter, and offers Retake.
**Spec:** docs/specs/157-measurement-retake-right-card/spec.md (Approved, Gate A)
**Created:** 2026-12-26

## Global Constraints

- Development-only; every route answers 404 with measurement mode off. No new route or parameter.
- "Nothing a collector sees may change": every file of `app/javascript/` but `controllers/measurement_controller.js` is unchanged; every new style rule matches only measurement mode's own classes.
- Test first. One commit per task, `<type>(157): …`, ending `Co-Authored-By: Claude Sonnet 5.6 <noreply@anthropic.com>`.
- Commands run from `app/`. One test run at a time. While the coordinator's HOLD stands: targeted `bin/rspec` on a few files only, no system files, no `bin/ci fast`.
- Order: T1 and T2 run now (model and request specs). T3 is all system examples, so it starts only when the HOLD lifts: its tests must be seen failing first. T4 may run before T3.

## Review Focus

1. **A choice spent by a shutter that filed nothing.** A choice is spent when a store starts, not at the shutter. T3: "keeps the choice when the reading fails".
2. **A redraw overwriting the page's target.** Every redrawn target is re-filled on connect. T3: "keeps a chosen row across a redraw".
3. **Two stores at once.** One queue. T3: "sends stores one at a time".
4. **Retake naming the previous card between a store's answer and its redraw.** The page writes `data-latest` before the request leaves `unanswered`. T3, AC-1.3's case.
5. **The photo replay's markup.** `script/scanner/photo_run.rb` reads `#measurement_panel`, `select[name=file]`, `.c-empty`, the `status` and `retry` targets. T2 keeps them; T3: "takes the target at a photo pick".

## Task T1: the latest capture

**Files:** `app/models/scanner/measurement_run.rb`, `spec/models/scanner/measurement_run_spec.rb`
**Satisfies:** AC-2.2 (the server's half)
**Produces:** `Scanner::MeasurementRun#latest_row → Row | nil`; `captured_at` with milliseconds.

**Test cases:** nil with no capture; the row of the latest `captured_at` across rows (a retake of an earlier row becomes the latest, each capture under `travel_to` so no two share a millisecond); a record with no `captured_at` is skipped; a record with whole seconds compares by time with one with milliseconds; a tie goes to the later manifest row; a new record's `captured_at` matches `\.\d{3}Z`.

```ruby
# The row holding the run's latest stored capture (spec 157 AC-2.2), or nil with none: what Retake names. Times are
# compared as times (older records have whole seconds); a tie goes to the later manifest row. Reads every capture's JSON.
#
# @return [Row, nil]
def latest_row
  stamped = rows.each_with_index.filter_map do |row, index|
    at = captures(row).filter_map { it["captured_at"] && Time.iso8601(it["captured_at"]) }.max
    [ [ at, index ], row ] if at
  end
  stamped.max_by(&:first)&.last
end
```

In `record!`: `"captured_at" => Time.current.utc.iso8601(3)`.

## Task T2: the page's markup

**Files:** `app/controllers/concerns/measurement_mode.rb`, `app/views/scanners/_scanner.html.erb`, `app/views/scanner/measurements/{_panel,_run_button,_run_sheet}.html.erb`, new `_retake.html.erb`, `app/assets/stylesheets/wyrms_hoard/additions.css`, `spec/requests/scanner/measurements_spec.rb`
**Satisfies:** AC-1.1, AC-1.4, AC-1.5 (styles), AC-2.1, AC-2.2, AC-4.1

**Test cases (request):** the top-bar button reads "Next: IMG_1.jpeg · 0 of 2 · full"; all rows done: "All done", the select's selected option is the disabled "Choose a card"; Retake is in the markup and `hidden` with no capture; after a capture its stream replaces `measurement_retake` and names that row, and still does after a Skip and on a reload; the hint reads "Next pending:"; and a guard that passes before the change too (AC-4.1): with measurement mode on and off, `/scanner`'s `main.c-scan` names no `measurement` in `data-controller`/`data-action` and the page has no `data-measurement-*`, no `#measurement*` id and no Retake button.

- `panel_locals` gains `latest: measurement_run.latest_row&.file`. `render_panel` adds `turbo_stream.replace("measurement_retake", partial: "scanner/measurements/retake", locals:)`. Strict locals: `_panel` adds `latest: nil`, `_run_sheet` adds `**` (it renders `_panel` by name); `_run_button` already has `**`.
- `_scanner.html.erb`: build the `main`'s `data` hash as today, and only when `measurement` merge in: `controller` + ` measurement`; `action` + `card-reader:read->measurement#store turbo:submit-end@document->measurement#submitted click@document->measurement#clicked` (only what today's controller has); `measurement_captures_url_value`, `measurement_events_url_value`, `measurement_keep_frames_value`. Only `if measurement`, the bottom bar gains class `c-scan__bottom--measure` and renders `_retake` between the count and the main button.
- `_panel.html.erb`: the `<section>` loses `data-controller`, the three values and `data-action`. The select: options `[ [ "Choose a card", "" ] ] + rows` each row with `{ data: { status: } }` (one `run.status(row)` call per row), `selected: next_row&.file.to_s`, `disabled: ""`, `data: { measurement_target: "row" }`. Hint "Next pending: ‹file›, expected ‹card›." `data-action="measurement#retry"` stays.
- `_run_button.html.erb` body: `<span class="c-scan__run-next" data-measurement-target="next"><%= next_row ? "Next: #{next_row.file}" : "All done" %></span>` then `<span class="c-scan__run-rest">· n of m · framing</span>`. The button stays a flex row, so the two are block boxes: only the count is cut, and no ellipsis is reserved after the file. System examples match the button's words with `normalize_ws: true` (the existing ones too); request examples `squish`.
- `_retake.html.erb`:

```erb
<%# locals: (latest:, **) %>
<%= tag.button type: "button", id: "measurement_retake", class: "c-btn c-btn--secondary c-scan__retake", hidden: latest.nil?,
      data: { measurement_target: "retake", latest: latest } do %>
  <span>Retake</span> <b data-measurement-target="retakeFile"><%= latest %></b>
<% end %>
```

- CSS: replace the `.c-scan__run` rule (a flex row with no gap, 8px sides, `max-width:48%`: at 360px that holds "Next: ‹13 characters›" and leaves the destination at least 44px beside "Done"), and add beside it:

```css
.c-scan__run { box-sizing:border-box; flex:none; justify-content:flex-start; gap:0; min-height:44px; max-width:48%; padding:0 var(--space-2); overflow:hidden; white-space:nowrap; }
.c-scan__run-next { box-sizing:border-box; flex:none; max-width:100%; overflow:hidden; text-overflow:ellipsis; }
.c-scan__run-rest { box-sizing:border-box; flex:0 1 auto; min-width:0; margin-left:var(--space-1); overflow:hidden; text-overflow:ellipsis; }
.c-scan__bottom--measure { gap:var(--space-2); padding-left:calc(var(--space-3) + env(safe-area-inset-left)); padding-right:calc(var(--space-3) + env(safe-area-inset-right)); }
.c-scan__bottom--measure .c-scan__count { box-sizing:border-box; width:64px; }
.c-scan__bottom--measure .c-scan__main { padding:0 var(--space-2); }
.c-scan__retake { box-sizing:border-box; flex:none; flex-direction:column; gap:0; width:88px; height:56px; padding:0 var(--space-1); font:400 12px/16px var(--font-sans); }
.c-scan__retake b { box-sizing:border-box; max-width:100%; overflow:hidden; text-overflow:ellipsis; white-space:nowrap; font:400 12px/18px var(--font-mono); }
```

After T2 the old controller still works: its targets are found under `main`, and only its own actions are named. It would post a blank row for "Choose a card"; T3 ends that before anything is pushed.

## Task T3: the target in the page

**Files:** `app/javascript/controllers/measurement_controller.js`, `app/views/scanners/_scanner.html.erb`, `app/views/scanner/measurements/{_panel,_retake}.html.erb`, `spec/system/scanner_measurement_spec.rb`
**Descriptors added with the methods they name:** on `main`, `click->measurement#shutter:capture change->measurement#shutter:capture`; on the select, `change->measurement#choose`; on Skip's `button_to`, `data: { action: "measurement#skip" }`; on Retake, `data: { action: "card-reader#scanAgain measurement#retake" }`.
**Satisfies:** AC-1.2, AC-1.3, AC-1.5, AC-2.3–2.5, AC-3.1–3.6

**Test cases (system, a three-row manifest):**
- "names the next row, and Retake files a retake under the captured one" (1.1, 2.2–2.4)
- "keeps the target fixed at the shutter when a row is chosen during the reading" (3.1): click Capture and change the select in one script
- "names the next row while a store is unanswered, and sends stores one at a time" (1.3, 3.4): hold `/measurement/captures` in a `fetch` stub
- "keeps a chosen row across a redraw" (1.2): the redraw is a held store's answer (a Skip would drop the choice)
- "keeps a failed capture for Store again and returns the target to it" (3.5); "offers nothing after a refusal" (3.6): `stub_const("Scanner::MeasurementRun::MAX_STRIP_BYTES", 1)` gives the 422
- "stores nothing with no card chosen, and says so" (1.4, 3.3)
- "keeps the choice when the reading fails" (3.2): the camera controller's `grab` throws; and, for a choice made during a reading that fails, a picked file that is no image (`read()`'s catch), the select changed in the same script
- "disables Retake while a card is being read" (2.5): `hold_readings`
- "takes the target at a photo pick" (photo replay contract): `pick_synthetic_photo`
- "fits the target and the buttons at 360px" (1.5): `open_scanner_frame(width: 360, height: …, path: scanner_measurement_path)`, after `document.fonts.ready`, with a 13-character file (`IMG_1234.jpeg`) as the target, the torch, a sitting open ("Done" shown) and a result showing ("Scan again"): the next span is not cut (`scrollWidth <= clientWidth`) and its right edge is inside the run button's content box; the main button's text is inside it (`scrollWidth <= clientWidth`); Retake and the destination are at least 44px wide; `.c-scan__top` does not overflow; the stage is the size of `/scanner`'s

The controller, whole (the `submitted`, `clicked`, `event`, `png`, `csrfToken` parts as today):

```js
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
    // today's FormData, with capture[file] = file
  }

  async post(file, body) {
    try {
      const response = await fetch(this.capturesUrlValue, { method: "POST", body: await body, signal: AbortSignal.timeout(STORE_TIMEOUT_MS),
        headers: { Accept: "text/vnd.turbo-stream.html", "X-CSRF-Token": csrfToken() } })
      if (!response.ok && response.status !== 422) throw new Error(`HTTP ${response.status}`)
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

  get retakeRow() {
    return this.unanswered.includes(this.lastRead) ? this.lastRead : this.latest ?? this.retakeTarget.dataset.latest ?? ""
  }

  get mainButton() { return this.element.querySelector("[data-scan-main]") }

  get reading() { return this.mainButton?.getAttribute("aria-busy") === "true" }
}
```

Its header comment states the target, the default, when a choice is spent and the one queue (spec 157). The existing example at `scanner_measurement_spec.rb:80` expects the old failure words and takes the new ones, which name the file.

## Task T4: documents

**Files:** `docs/architecture/scanner.md` (measurement mode's section, the Accepted limits line that says #419 is open, Sources), `docs/design-system/components/Scanner.md` (the Measurement mode bullet: the button's words, Retake, the bottom bar)
**Satisfies:** the spec's "Area docs that change". Verified by reading, recorded in `verification.md`.
