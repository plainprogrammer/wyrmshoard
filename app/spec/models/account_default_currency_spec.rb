require "rails_helper"

# Spec 101 decision 4: a visitor has no account and is shown what a new account would start with.
RSpec.describe "Account.default_currency_code", type: :model do
  let(:described_class) { Account }

  def default_to(code) = allow(Rails.configuration.x).to receive(:default_currency).and_return(WyrmsHoard::Currency.fetch!(code))

  it "is what a new account starts with", :aggregate_failures do
    expect(described_class.default_currency_code).to eq("USD")
    expect(described_class.new.currency).to eq("USD")
    default_to("EUR")
    expect(described_class.default_currency_code).to eq("EUR")
    expect(described_class.new.currency).to eq("EUR")
  end

  it "is a String code of the supported currencies" do
    default_to("GBP")

    expect(described_class.default_currency_code).to eq("GBP")
  end
end
