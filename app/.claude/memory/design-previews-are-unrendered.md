---
name: design-previews-are-unrendered
description: No spec renders docs/design-system/previews/*.html; look at a changed one with a throwaway system spec that screenshots its file:// URL
metadata:
  type: reference
---

No spec renders the design-system previews (`docs/design-system/previews/*.html`); only file-content guards read them.

To see a changed one, write a throwaway system spec outside the repository that calls
`page.driver.browser.navigate.to("file://…")` and `page.driver.browser.save_full_page_screenshot(path)`, run it with
`bin/rspec <path>`, and read the images (spec 124). Don't commit it.
