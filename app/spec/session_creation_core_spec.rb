require "rails_helper"

# Spec 175: a waiting account has no session, which holds only while one method makes every session. A new way to insert
# one belongs in User#start_session, which reads the mark in the write that inserts.
RSpec.describe "The code that makes sessions", type: :config do # rubocop:disable RSpec/DescribeClass -- it reads files, not a class
  it "only User#start_session inserts a session" do
    ways = "create|new|build|insert|upsert|find_or_create|find_or_initialize|first_or_create|push|concat"
    inserts = /\bsessions\.(#{ways})|\bSession\.(#{ways})|\bsessions\s*<</

    found = Rails.root.glob("{app,lib}/**/*.{rb,erb,rake}").select { it.read.match?(inserts) }

    expect(found.map { it.relative_path_from(Rails.root).to_s }).to eq([ "app/models/user.rb" ])
  end
end
