# Spec 116 verification

## Documents and the release hold (T11), verified by reading, 2026-12-24

- **AC-4.2:** `docs/releasing.md` holds no hold on a release for #490: the paragraph under "Cutting a release" is gone. Its Unreleased notes say an export is format version 5 and carries the wish list, and that an instance on an older release can't read a version 5 file.
- **Area docs:** the new statements of `docs/architecture/data-portability.md` and `docs/architecture/collection-and-lots.md` cite their spec criterion, decision or ADR 0035, and were written against the code, not the plan.
- **`bin/ci checks`:** passed (`Continuous Integration passed`, exit 0).

## Performance (NFR)

Not measured yet. `spec/requests/collection_import_wish_timing_spec.rb` (T10) was run only at a reduced size (500 lots, 100 wishes) on a loaded machine, to prove it runs; those times mean nothing. To measure at the full size, from `app/`, with nothing else running a suite:

```sh
SCANNER_TIMING=1 bin/rspec spec/requests/collection_import_wish_timing_spec.rb
```

## Open

- Spec Open Questions 1, 2, 3 and 5 wait for the maintainer, so ADR 0035 stays Proposed.
