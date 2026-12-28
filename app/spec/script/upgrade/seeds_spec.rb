require "rails_helper"
require Rails.root.join("script/upgrade/rules").to_s

RSpec.describe "Upgrade seeds", :upgrade do
  let(:seeds) { Rails.root.join("script/upgrade/seeds") }
  let(:database) { ActiveRecord::Base.lease_connection.raw_connection }

  def run_seed(name)
    original = $stdout
    $stdout = StringIO.new
    load seeds.join(name).to_s
    $stdout.string
  ensure
    $stdout = original
  end

  def summary(output) = JSON.parse(output.lines.grep(/\AUPGRADE-SEED-COMPLETE /).last.delete_prefix("UPGRADE-SEED-COMPLETE "))

  describe "next.rb, run on the code under test" do
    it "prints the completion line with what the harness reads (AC-2.2)", :aggregate_failures do
      facts = summary(run_seed("next.rb"))
      expect(facts.keys).to contain_exactly("release", "password", "marker", "locations", "users")
      expect(facts["users"].map { it["email"] }).to eq(%w[ada@upgrade.example grace@upgrade.example])
      expect(facts["users"].first["lots"]).to be >= 2000
      expect(facts["users"].first["names"].size).to eq(50)
      expect(facts["users"].last).to include("lots" => 0, "names" => [])
      expect(facts["locations"]).to eq([ "Binder A", "Shelf B" ])
    end

    it "gives the next seed a household of two, joined by a code, beside a live one (spec 090 AC-6.4, spec 120 AC-4.5)", :aggregate_failures do
      run_seed("next.rb")
      expect(Membership.count).to eq(User.count)
      two = Household.all.select { it.memberships.count == 2 }
      expect(two.map { it.memberships.manager.count }).to eq([ 1 ])
      expect(two.first.users.map(&:email_address)).to contain_exactly("ada@upgrade.example", "mary@upgrade.example")
      expect(Household::Invitation.live.map { it.household.users.map(&:email_address) }).to eq([ [ "grace@upgrade.example" ] ])
      expect_household_invariants!
      expect(Upgrade::SeedExceptions.load(seeds.join("../seed_exceptions.yml"), "next").entries).to be_empty
    end

    it "gives the next seed an owed notice and keeps its household of two (spec 122 AC-4.4)", :aggregate_failures do
      run_seed("next.rb")

      expect(User.where.not(removed_from_household: nil).pluck(:email_address, :removed_from_household))
        .to eq([ [ "joan@upgrade.example", Household.name_for(User.find_by!(email_address: "ada@upgrade.example").name) ] ])
      two = Household.all.select { it.memberships.count == 2 }
      expect(two.map { it.users.map(&:email_address).sort }).to eq([ %w[ada@upgrade.example mary@upgrade.example] ])
      expect_household_invariants!
    end

    it "gives the next seed one account still waiting to be confirmed, which the harness does not sign in (spec 175)", :aggregate_failures do
      facts = summary(run_seed("next.rb"))
      waiting = User.where.not(unconfirmed_since: nil)

      expect(waiting.pluck(:email_address)).to eq([ "linus@upgrade.example" ])
      expect(waiting.sole.sessions).to be_empty
      expect(facts["users"].map { it["email"] }).not_to include("linus@upgrade.example")
    end

    it "gives the next seed two members' working state in one household collection (spec 123 decision 9)", :aggregate_failures do
      run_seed("next.rb")
      shared = Account.shared.sole
      ada, mary = %w[ada mary].map { User.find_by!(email_address: "#{it}@upgrade.example") }

      expect(shared.number_entries.map(&:user)).to contain_exactly(ada, mary)
      expect(shared.scanner_sittings.map(&:user)).to eq([ mary ])
      expect([ NumberEntry, Scanner::Sitting, ImportUpload ].map { it.where(user_id: nil).count }).to eq([ 0, 0, 0 ])
    end

    it "fills every table db/schema.rb creates, except those listed under next (AC-2.6, FR-7)" do
      run_seed("next.rb")
      schema_tables = Rails.root.join("db/schema.rb").read.scan(/^  create_table "([^"]+)"/).flatten
      listed = Upgrade::SeedExceptions.load(seeds.join("../seed_exceptions.yml"), "next").entries
      # Active Record's connection answers rows as hashes, which Upgrade::Compare (written for a plain SQLite3::Database) reads as
      # name/value pairs: with them the rule saw no table at all, so it passed whatever the seed left empty and failed any listed exception.
      database.results_as_hash = false
      problems, = Upgrade::SeedExceptions.coverage(database, listed, label: "next", seed: "script/upgrade/seeds/next.rb", only: schema_tables)
      expect(problems).to be_empty
    ensure
      database.results_as_hash = true
    end

    it "fills every table of the prices database, except those listed under next (spec 081 AC-6.6)" do
      run_seed("next.rb")
      tables = Rails.root.join("db/prices_structure.sql").read.scan(/^CREATE TABLE (?:IF NOT EXISTS )?"([^"]+)"/).flatten - %w[schema_migrations ar_internal_metadata]
      listed = Upgrade::SeedExceptions.load(seeds.join("../seed_exceptions.yml"), "next").entries
      prices = PricesRecord.lease_connection.raw_connection
      prices.results_as_hash = false # as for the primary above: Upgrade::Compare reads rows as arrays
      problems, = Upgrade::SeedExceptions.coverage(prices, listed, label: "next", seed: "script/upgrade/seeds/next.rb", only: tables)
      expect([ tables.size, problems ]).to eq([ 5, [] ])
    ensure
      prices&.results_as_hash = true
    end

    it "leaves what AC-2.3 asks for" do
      run_seed("next.rb")
      expect(Upgrade::Compare.seed_problems(database)).to be_empty
    end

    it "gives one account a currency other than the default (spec 038 AC-4.7)", :aggregate_failures do
      run_seed("next.rb")
      expect(User.find_by!(email_address: "grace@upgrade.example").account.currency).to eq("EUR")
      expect(Account.default_currency_code).not_to eq("EUR")
    end

    it "schedules a job with the marker argument a year ahead" do
      expect { run_seed("next.rb") }.to have_enqueued_job(Catalog::RefreshJob).with("mtg", "upgrade-marker")
    end
  end

  describe "both seeds' source" do
    it "parses, names no constant and prints one completion line", :aggregate_failures do
      %w[0.2.1.rb next.rb].each do |name|
        source = seeds.join(name).read
        expect { RubyVM::InstructionSequence.compile(source) }.not_to raise_error
        expect(source).not_to match(/^\s*[A-Z][A-Za-z_]*\s*=[^=]/)
        expect(source.scan("UPGRADE-SEED-COMPLETE").size).to eq(1)
      end
    end
  end

  describe "0.2.1.rb" do
    it "uses nothing that arrived after v0.2.1" do
      expect(seeds.join("0.2.1.rb").read).not_to match(/\b(Location|NumberEntry|ImportUpload|ActiveStorage|Catalog::Operation)\b/)
    end
  end
end
