# PriceRefreshLog

The admin's page at `/admin/price_refreshes` (spec 132): the price refresh runs, newest first, a row each, with the days that had no run stated between them. It only reads, so it has nothing to start.

**Markup**: a `c-pagehead` with the source's name and the number of runs, and a link to Jobs (repeated as a `c-admin__add` button for phones), then one `ol.c-list.c-runlog__list` of runs and missed days, and the `Pager`. `main` carries `c-runlog`.

```html
<main class="c-main c-runlog">
  <div class="c-pagehead">
    <div>
      <h1 class="c-pagehead__title">Price refreshes</h1>
      <p class="c-pagehead__stats">Example prices · 42 runs</p>
    </div>
    <div class="c-pagehead__actions"><a class="c-btn c-btn--secondary" href="/admin/jobs">Jobs</a></div>
  </div>
  <p><a class="c-btn c-btn--secondary c-admin__add" href="/admin/jobs">Jobs</a></p>

  <ol class="c-list c-runlog__list">
    <li class="c-runlog__gap">No run for 2 days, 23 Dec 2026 to 24 Dec 2026.</li>
    <li class="c-runlog__run" id="price_refresh_run_12">
      <div class="c-runlog__head">
        <time datetime="2026-12-22T03:15:00Z">22 Dec 2026 03:15 UTC</time>
        <span class="c-runlog__status">Failed</span>
      </div>
      <p class="c-runlog__reason">The source's file couldn't be understood.</p>
      <p class="c-runlog__counts">5 changed · 0 newly priced · 0 removed · 0 unchanged</p>
      <p><a href="/admin/jobs?status=failed">Failed jobs</a></p>
      <p class="c-runlog__size">Prices database Not measured</p>
      <details class="c-runlog__details">
        <summary>Run details<span class="c-sr">, 22 Dec 2026 03:15:00 UTC</span></summary>
        <dl class="c-details">
          <div><dt>Closed at</dt><dd><time datetime="2026-12-22T03:16:00Z">22 Dec 2026 03:16 UTC</time></dd></div>
          <div><dt>Technical detail</dt><dd>Prices::Sources::IntegrityError: no date</dd></div>
        </dl>
      </details>
    </li>
  </ol>
  <!-- the Pager, when there is more than one page -->
</main>
```

- Every run has the same shape whatever its end: the start in UTC, the status in a word, semibold, then what happened in words. No status is collapsed, dimmed, coloured or hidden, so a run of failed days looks as much like the log as a run of good ones (spec 132 decision 4).
- What follows the head depends on the status. A finished run shows its counts; a failed run its sentence, its counts when any is above 0 and the link "Failed jobs"; a skipped run "Skipped:" and its reason; a running run its counts when any is above 0, and how long it has made no progress once it is left behind.
- The counts are one line, joined by a middle dot. "removals withheld" is there only when above 0, and reads "1 removal withheld" for one.
- A closed run ends with the prices database's size, or "Not measured" (`Details` says why this page doesn't write "Unknown").
- The other figures are in a closed native `<details>`, "Run details", holding a `Details` list, so it opens with no script. A visually hidden (`c-sr`) start time to the second follows the words, so each disclosure on the page has a name of its own. A figure the run doesn't have is left out, and a run with none has no disclosure.
- A missed-days row is a sentence, not a run: `ink-muted` on `surface-sunken`, `space-2` of padding.
- `c-list` supplies only the `line` divider; both kinds of row take block flow (`c-list`'s rows are flex). Every line breaks inside a word (`overflow-wrap:anywhere`), so a long file name or error never scrolls the page sideways at 360px. No value in the list is `is-data`: `c-list`'s `is-data` doesn't wrap.
- The summary takes the `focus` ring on `:focus-visible`. The summary and the link "Failed jobs", which stands alone on its line, take the 44px floor on a coarse pointer.
- With no run yet the page shows an `EmptyState`, "No price refresh has run yet. Prices appear after the first daily refresh.", and no list and no pager.
- The source's name comes from its stored row; the page's markup never names a source.

**Why a new pattern**: `AdminCatalog`'s recent runs are one line each inside a panel (`c-runs`), with no room for a sentence, counts and a disclosure. The log composes `c-list`, `Details`, `Pager` and `EmptyState`, and adds only the rows' own rules in `wyrms_hoard/additions.css`, in the block headed "Price refresh log (spec 132)".
