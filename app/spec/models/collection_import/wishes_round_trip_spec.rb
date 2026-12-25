require "rails_helper"

# Spec 116 AC-3.1, AC-3.6: the wishes of an export come back as they were.
RSpec.describe "Wishes through an export and an import", type: :model do
  let(:source) { create(:user) }
  let(:target) { create(:user) }

  def listed(account)
    account.wishes.reload.includes(:identity, :entry).map do |wish|
      [ wish.identity.external_key, wish.entry&.external_key, wish.finish, wish.quantity, wish.max_price_cents, wish.note ]
    end
  end

  def export(user) = JSON.parse(CollectionExport.new(account: user.account.reload, at: Time.utc(2026, 12, 24, 12)).to_json)

  def apply!(user, data)
    upload = store_import!(account: user.account, data:)
    CollectionImport::Apply.new(account: user.account.reload, fingerprint: upload.fingerprint, confirmed: true).call
  end

  def exported
    entry = import_printing
    create(:wish, account: source.account, identity: entry.identity, note: "first copy")
    create(:wish, account: source.account, entry:, finish: "foil", quantity: 3, max_price_cents: 450)
    export(source)
  end

  it "restores an any-printing wish and a printing wish into an empty account", :aggregate_failures do
    original = exported

    expect(apply!(target, original).outcome).to eq(:applied)
    expect(listed(target.account)).to match_array(listed(source.account))
  end

  def newest(account) = Wish::List.new(account: account.reload, currency: "USD", sort: "newest").rows.map { |row| [ row.name, row.wish.created_at, row.wish.updated_at ] }

  it "restores both times, so the Newest order is the source's to the second", :aggregate_failures do
    { "Opt" => [ 3, 0.25 ], "Abrade" => [ 1, 0.5 ], "Shock" => [ 2, 0.75 ] }.each do |name, (hour, fraction)|
      added = Time.utc(2026, 10, 1, hour) + fraction
      create(:wish, account: source.account, identity: create(:catalog_identity, name:), created_at: added, updated_at: added + 60)
    end

    apply!(target, export(source))

    expect(newest(target.account).map(&:first)).to eq(%w[Opt Shock Abrade])
    expect(newest(target.account)).to eq(newest(source.account).map { |name, *times| [ name, *times.map { it.change(usec: 0) } ] })
  end

  # A wish can be stored as changed before it was added: applied with times in the future and then edited, or a clock set back.
  it "writes such a wish as changed when it was added, so the account's own export has nothing to change", :aggregate_failures do
    held_wish(source.account, identity: create(:catalog_identity), added_at: "2027-01-01T00:00:00Z", changed_at: "2026-10-01T10:00:00Z")

    data = export(source)
    import = CollectionImport.new(account: source.account.reload, file: import_io(data))

    expect(data["wishes"].first.values_at("added_at", "changed_at")).to eq([ "2027-01-01T00:00:00Z" ] * 2)
    expect([ import.refused?, import.wish_problem_rows, import.plan.nothing_to_change? ]).to eq([ false, [], true ])
  end

  it "then has nothing to change" do
    original = exported
    apply!(target, original)

    expect(CollectionImport.new(account: target.account.reload, file: import_io(original)).plan.nothing_to_change?).to be(true)
  end
end
