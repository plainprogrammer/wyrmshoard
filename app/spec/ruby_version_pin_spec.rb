require "rails_helper"

# `.ruby-version` stays at the repository root, where CI, mise and the hooks read it, but the image is built from app/
# and can't see it, so the Dockerfile names the version again (spec 095 decision 6, AC-5.2). The two must not drift.
#
# The Dockerfile names it in the `FROM` line itself, a literal tag and no `ARG`: Dependabot's Dockerfile parser does no
# `ARG` substitution, so only a literal tag lets its `docker` entry see the base image (issue #508).
RSpec.describe "The Ruby version pinned twice", type: :model do
  let(:dockerfile) { Rails.root.join("Dockerfile").read }

  it "is the root .ruby-version in the Dockerfile's FROM tag" do
    pinned = RepositoryRoot.path(".ruby-version").read.strip.delete_prefix("ruby-")
    declared = dockerfile[%r{^FROM docker\.io/library/ruby:(\d+\.\d+\.\d+)-slim AS base$}, 1]

    expect(declared).to eq(pinned)
  end

  it "has no RUBY_VERSION argument left to drift from the FROM tag" do
    expect(dockerfile).not_to match(/^ARG RUBY_VERSION\b/)
  end
end
