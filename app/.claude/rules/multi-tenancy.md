# Multi-Tenancy

- ✓ Row-level tenancy with one consistent foreign key (`account_id`) on every tenant-owned table — never mix `team_id`/`org_id`/`tenant_id`.
- ✓ `Current.account` is the working collection, resolved once a request from the session's choice and the user's membership (spec 123, ADR 0036): the user's own account, or their household's. Fail closed when it's nil. Read the user's own with `Current.user.account` only where you mean their own whatever they work in, and never take an account or a household from a request, a cookie or a session field.
- ✓ Scope every query through the tenant (`Current.account.collections.find(params[:id])`); bare `Model.find(params[:id])` on tenant data is a bug.
- ✓ A write lands only in the collection its page was drawn for (spec 123 decision 7): a form carries `kind` (`DrawnForHelper` adds it), and `ApplicationController` refuses another's before the action runs. A controller whose requests read and write no collection says `acts_on_no_collection`; a GET whose answer is of one collection names itself with `drawn_for_reads`.
- ✓ A write of two accounts goes only through `Household::Crossing` (ADR 0038), which reads both inside its write; every other request works in one collection, but for a crossing's page (`CrossesCollections`), which also reads the other collection's places, decks and currency to draw itself and writes nothing; a write of a lot reads it again inside its own transaction.
- ✓ Working state (a number-entry list, a scanner sitting, a stored import upload) is one member's own in each collection: read it by account and member (`Current.account.scanner_sitting(Current.user)`), and remove it through its model. What a session holds (a bulk selection, an Undo) is found by session and `Current.account` together (spec 123 decision 9).
- ✓ Pass the account (or a record owning it) into every job and restore `Current.account` before the job body runs.
- ✓ Add a request spec per tenant-scoped resource proving another account's record returns 404.
- ✓ `households`, `memberships` and `household_invitations` are instance-level, not tenant-owned: read them through the user or the account, never through `Current.account`'s collections, and name none in a request. A household action on a member (a removal, spec 122, or a promotion, spec 130) names them by a user id looked up among the members of the signed-in user's own household, so anyone else's id is a 404. The household collection is a tenant like any account, reached only through the user's membership (`User#household_collection`, spec 123).
- ✓ Shared catalog data (e.g. Scryfall cards) is global; user-owned data (copies, conditions, prices paid, notes) is always tenant-scoped.
- ✗ Never use `unscoped` or cross-tenant queries without an explanatory comment.
- ✗ Don't cache tenant data under keys that omit the account.
- ✗ Don't broadcast Turbo Streams on channels not namespaced to the account/user.
