require "rails_helper"

# `.ruby-version` stays at the repository root, where CI, mise and the hooks read it, but the image is built from app/
# and can't see it, so the Dockerfile names the version again (spec 095 decision 6, AC-5.2). The two must not drift.
#
# The Dockerfile names it in the `FROM` line itself, a literal tag and no `ARG`, so Dependabot's `docker` entry reads the
# base image without `ARG` support (issue #508; `release-and-deploy.md` dates the reading).
RSpec.describe "The Ruby version pinned twice", type: :model do
  let(:dockerfile) { Rails.root.join("Dockerfile").read }

  it "is the root .ruby-version in the Dockerfile's FROM tag" do
    pinned = RepositoryRoot.path(".ruby-version").read.strip.delete_prefix("ruby-")
    declared = dockerfile[%r{^FROM docker\.io/library/ruby:(\d+\.\d+\.\d+)-slim AS base$}, 1]

    expect(declared).to eq(pinned), "no `FROM docker.io/library/ruby:X.Y.Z-slim AS base` line equal to .ruby-version in the Dockerfile"
  end

  it "has no RUBY_VERSION argument left to drift from the FROM tag" do
    expect(dockerfile).not_to match(/^ARG RUBY_VERSION\b/)
  end
end
