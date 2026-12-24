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

  def newest(account) = Wish::List.new(account: account.reload, sort: "newest").rows.map { |row| [ row.name, row.wish.created_at, row.wish.updated_at ] }

  it "restores both times, so the Newest order is the source's to the second", :aggregate_failures do
    { "Opt" => [ 3, 0.25 ], "Abrade" => [ 1, 0.5 ], "Shock" => [ 2, 0.75 ] }.each do |name, (hour, fraction)|
      added = Time.utc(2026, 10, 1, hour) + fraction
      create(:wish, account: source.account, identity: create(:catalog_identity, name:), created_at: added, updated_at: added + 60)
    end

    apply!(target, export(source))

    expect(newest(target.account).map(&:first)).to eq(%w[Opt Shock Abrade])
    expect(newest(target.account)).to eq(newest(source.account).map { |name, *times| [ name, *times.map { it.change(usec: 0) } ] })
  end

  it "then has nothing to change" do
    original = exported
    apply!(target, original)

    expect(CollectionImport.new(account: target.account.reload, file: import_io(original)).plan.nothing_to_change?).to be(true)
  end
end
