# Verification: spec 130 (make a member a manager, or stop being one)

Spec: [`spec.md`](spec.md) v0.3.1. Issue [#383](https://github.com/plainprogrammer/wyrmshoard/issues/383).

## Implementation review

SPEC-ALIGNED (read-only review on Opus, high effort, at `59db66c2` with the two browser specs as then written, 2026-12-25):
no Critical and no Important finding, five Minor. It found no contract drift and judged all five Review Focus entries
handled. One fix pass:

| # | Finding | Outcome |
|---|---|---|
| M1 | No test failed if the delete judged the deleted user's own role from the `membership` association | A committed example swaps both roles after the association is loaded (`spec/models/user_spec.rb`) |
| M2 | The specs index did not record every supersession in both directions | Row 130 names 122 AC-2.1 and ruling P2's page; row 113 says 130 ends 122's supersession of decision 6 |
| M3 | An admin's refused delete can raise if a promotion commits between the refusal and the words for it: nothing is written, and the admin sees an error page. A member leaving in the same gap already did this | Not changed here: the admin users controller is spec 131's this wave. Owed to the maintainer |
| M4 | No example asserts the separator added to the design proof's sample markup | Not changed: the real separator is asserted by `spec/requests/household_roles_page_spec.rb` |
| M5 | A header comment in `spec/system/design_system_households_spec.rb` said no household view exists | Corrected |

The review also noted that no browser example covered the only manager's write, which redirects to the address its
button was on; one was added to `spec/system/household_roles_spec.rb`.
