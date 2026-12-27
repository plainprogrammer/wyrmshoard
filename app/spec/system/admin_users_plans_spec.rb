require "rails_helper"

# Spec 162 AC-1.12: with hosted mode on, the admin users page, which gains a column, and the plan page hold household and
# user names of 100 characters with no space, and each plan's name and limits can be read on a phone. Firefox won't open a
# window narrower than 500px, so each width is a frame (spec/support/narrow_frame.rb).
RSpec.describe "A household's plan on the admin pages", :hosted, type: :system do
  # The words of +selector+'s elements in the frame that are drawn on two lines. A word of 40 characters or more is left
  # out: a name with no space has to break.
  def broken_words(selector)
    within_narrow_frame do
      page.evaluate_script(<<~JS, selector)
        Array.from(document.querySelectorAll(arguments[0])).flatMap((element) => {
          const walker = document.createTreeWalker(element, NodeFilter.SHOW_TEXT)
          const broken = []
          while (walker.nextNode()) {
            for (const word of walker.currentNode.data.matchAll(/\\S+/g)) {
              const range = document.createRange()
              range.setStart(walker.currentNode, word.index)
              range.setEnd(walker.currentNode, word.index + word[0].length)
              const lines = new Set(Array.from(range.getClientRects()).filter((rect) => rect.width > 0).map((rect) => Math.round(rect.top)))
              if (lines.size > 1 && word[0].length < 40) broken.push(word[0])
            }
          }
          return broken
        })
      JS
    end
  end

  # For each of +selector+'s elements in the frame: how many lines its text takes, and at how many different edges those
  # lines start.
  def line_starts(selector)
    within_narrow_frame do
      page.evaluate_script(<<~JS, selector)
        Array.from(document.querySelectorAll(arguments[0]), (element) => {
          const walker = document.createTreeWalker(element, NodeFilter.SHOW_TEXT)
          const starts = new Map()
          while (walker.nextNode()) {
            const range = document.createRange()
            range.selectNodeContents(walker.currentNode)
            for (const rect of range.getClientRects()) {
              if (rect.width < 8) continue
              const top = Math.round(rect.top)
              starts.set(top, Math.min(starts.get(top) ?? Infinity, Math.round(rect.left)))
            }
          }
          return [ starts.size, new Set(starts.values()).size ]
        })
      JS
    end
  end

  def put_on(user, key) = user.membership.reload.household.update!(plan_key: key)

  context "with names of 100 characters" do
    let(:owner) { create(:user, name: "O" * 100) }
    let(:member) { join_household(create(:user, name: "M" * 100), of: owner) }
    let(:alone) { create(:user, name: "L" * 100) }

    before do
      [ member, owner, alone ].each { it.membership.reload.household.update!(name: "H" * 100) }
      put_on(owner, "collector_plus")
      alone.membership.household.update_column(:plan_key, "gold")
      create(:lot, account: household_collection_of(owner), quantity: 1204)
      system_sign_in_as(create(:admin, name: "Ann"))
    end

    it "never scrolls sideways, on a phone or a wide screen", :aggregate_failures do
      { admin_users_path => [ 360, 375, 700, 900, 1000, 1280 ], edit_admin_user_plan_path(owner) => [ 360, 375 ],
        edit_admin_user_plan_path(alone) => [ 360, 375 ] }.each do |path, widths|
        widths.each do |width|
          expect(open_in_narrow_frame(path, width:, ready: "main")).to eq([ width, true ]), "#{path} scrolls sideways at #{width}px"
        end
      end
    end

    it "shows each plan's name and limits at 360px", :aggregate_failures do
      open_in_narrow_frame(edit_admin_user_plan_path(owner), width: 360, ready: "main")

      within_narrow_frame do
        labels = all("label.c-check")
        expect(labels.size).to eq(Household::Plan::ALL.size)
        Household::Plan::ALL.zip(labels).each do |plan, label|
          expect(label).to have_text(plan.name).and have_text("catalog entries")
          expect(page.evaluate_script("arguments[0].getBoundingClientRect().right <= document.documentElement.clientWidth", label)).to be(true)
        end
      end
      expect(broken_words("label.c-check")).to be_empty
    end

    it "wraps what a plan allows as one sentence with its name at 360px", :aggregate_failures do
      open_in_narrow_frame(edit_admin_user_plan_path(owner), width: 360, ready: "main")

      lines = line_starts("label.c-check")

      expect(lines.map(&:first).max).to be > 1 # a phone's width wraps at least one plan
      expect(lines.map(&:last)).to all(eq(1)) # and every line of a label starts at the same edge
    end

    it "draws every plan's radio at one size at 360px" do
      open_in_narrow_frame(edit_admin_user_plan_path(owner), width: 360, ready: "main")

      widths = within_narrow_frame { page.evaluate_script("Array.from(document.querySelectorAll('label.c-check input'), (radio) => radio.getBoundingClientRect().width)") }
      expect(widths.uniq.size).to eq(1), "radios of #{widths}px"
    end
  end

  # The move page is drawn in the household page's layout too, with hints as paragraphs of its form: the plan page's rule for a
  # plain paragraph there must not reach them (the implementation review).
  it "leaves a hint of the move page at its own size", hosted: false do
    member = join_household(create(:user, name: "Sam"), of: create(:user, name: "Ada"))
    member.account.update!(currency: "EUR")
    lot = owned_printing(account: member.account, price_paid_cents: 210)
    system_sign_in_as(member)
    visit new_lot_crossing_path(lot)

    hint = find("form.c-form > p.c-field__hint", text: "Price paid")
    expect(page.evaluate_script("getComputedStyle(arguments[0]).fontSize", hint)).to eq("12px")
  end

  # The Plan column is one more than spec 131 measured the table with, so no word or address may break from 700px up, in
  # either layout. A phone's name column is narrower than a long address, with or without the plan.
  it "breaks no word of the users table from 700px", :aggregate_failures do
    owner = create(:user, name: "Samantha Thompson", email_address: "samantha.thompson@example.test")
    join_household(create(:user, name: "Bartholomew", email_address: "bartholomew@example.test"), of: owner)
    put_on(owner, "collector_plus")
    create(:lot, account: owner.account, quantity: 9999)
    system_sign_in_as(create(:admin, name: "Ann"))

    [ 700, 900, 950, 980, 1000, 1010, 1060, 1100, 1280 ].each do |width|
      expect(open_in_narrow_frame(admin_users_path, width:, ready: "main")).to eq([ width, true ]), "the page scrolls at #{width}px"
      broken = broken_words(".c-admin__users th, .c-admin__users td")
      expect(broken).to eq([]), "words break at #{width}px: #{broken}"
    end
  end
end
