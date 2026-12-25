require "rails_helper"

# Asking for a password reset link (spec 126): the request page, its answer and its limits.
RSpec.describe "Password reset requests", type: :request do
  include ActiveJob::TestHelper

  let!(:user) { create(:user, email_address: "ann@example.test") }
  let(:notice) { "If an account uses that address, a link to set a new password is on its way to it." }
  let(:refusal) { "Too many attempts. Try again in a few minutes." }

  # One request for a link. Clients are told apart by address; none here is a trusted proxy's.
  def ask(email = "ann@example.test", from: "198.51.100.1")
    post password_reset_path, params: { email_address: email }, env: { "REMOTE_ADDR" => from }
  end

  # An address nobody has, so only the client's and the instance's limits can refuse it.
  def fresh_address = "person#{SecureRandom.hex(6)}@example.test"

  def ask_often(times, from: "198.51.100.1") = times.times { ask(fresh_address, from:) }

  # The user id each queued delivery job holds, in order.
  def queued = enqueued_jobs.select { it["job_class"] == "PasswordReset::DeliveryJob" }.map { it[:args].first }

  def html = Nokogiri::HTML5(response.body)

  # The SQL one request for a link ran.
  def statements_of_asking(email)
    recorder = StatementRecorder.new
    ActiveSupport::Notifications.subscribed(recorder, StatementRecorder::EVENTS) { ask(email) }
    recorder.statements.map(&:sql)
  end

  def answer = [ response.status, response.location, flash[:notice] ]

  def accepted = [ 303, new_session_url, notice ]

  describe "with the feature on", :password_reset do
    it "links to the request page from sign-in", :aggregate_failures do
      get new_session_path

      link = html.at_css("main.c-auth > p > a")
      expect(link.text).to eq("Forgot your password?")
      expect(link["href"]).to eq(new_password_reset_path)
      expect(link["class"]).to eq("c-btn c-btn--secondary") # a bare link has no colour of the design system's here
    end

    it "shows one email field", :aggregate_failures do
      get new_password_reset_path

      expect(response).to have_http_status(:ok)
      main = html.at_css("main.c-auth")
      expect(main.at_css("h1.c-pagehead__title").text).to eq("Reset your password")
      expect(main.at_css("> p").text.squish)
        .to eq("Enter the email address you sign in with. If an account uses it, a link to set a new password is sent there.")
      expect(main.css("input:not([type=hidden]):not([type=submit])").map { it["type"] }).to eq([ "email" ])
      expect(main.at_css("label.c-field__label").text).to eq("Email")
      expect(main.at_css("input[type=submit]")["value"]).to eq("Send reset link")
      expect(main.at_css("form")["action"]).to eq(password_reset_path)
    end

    it "answers a user's address, in any case and spaced, and queues their job", :aggregate_failures do
      freeze_time

      [ "ann@example.test", "  ANN@Example.TEST " ].each do |email|
        expect { ask(email) }.to have_enqueued_job(PasswordReset::DeliveryJob).with(user.id, Time.current)
        expect(answer).to eq(accepted)
      end

      follow_redirect!
      expect(response.body).to include(notice)
    end

    it "answers an unknown, blank or malformed address the same and queues a job with no user", :aggregate_failures do
      [ "nobody@example.test", "", "   ", "not an address", "ann@example.test,bo@example.test" ].each do |email|
        clear_enqueued_jobs

        ask(email)

        expect(answer).to eq(accepted), email.inspect
        expect(queued).to eq([ nil ]), email.inspect
      end
    end

    # Each of these, handed to the lookup as it is, would find the user or break the page (FR-1).
    it "reads a parameter that is no string as blank", :aggregate_failures do
      [ [ "ann@example.test" ], [ "" ], { "a" => "ann@example.test" } ].each do |value|
        clear_enqueued_jobs

        ask(value)

        expect(answer).to eq(accepted), value.inspect
        expect(queued).to eq([ nil ]), value.inspect
      end

      post password_reset_path
      expect(answer).to eq(accepted)

      ask_often(10, from: "198.51.100.2")
      ask([ "ann@example.test" ], from: "198.51.100.2")
      expect(response).to have_http_status(:too_many_requests)
      expect(html.at_css("input#email_address")["value"]).to be_blank
    end

    it "runs the same queries for a known and an unknown address and queues one job each", :aggregate_failures do
      token = User.token_definitions.fetch(:password_reset)
      allow(PasswordResetMailer).to receive(:link).and_call_original
      allow(token).to receive(:generate_token).and_call_original
      allow(BCrypt::Password).to receive(:create).and_call_original

      statements = [ "ann@example.test", "nobody@example.test" ].map { statements_of_asking(it) }

      expect(statements.first).to eq(statements.last)
      expect(statements.first.grep(/"users"\."email_address" =/).size).to eq(1)
      expect(queued).to eq([ user.id, nil ])
      expect(PasswordResetMailer).not_to have_received(:link)
      expect(token).not_to have_received(:generate_token)
      expect(BCrypt::Password).not_to have_received(:create)

      # The job is where the mail and the token are made, so the three spies above would have seen the request do it.
      perform_enqueued_jobs
      expect(PasswordResetMailer).to have_received(:link).once
      expect(token).to have_received(:generate_token).once
    end

    it "sends a signed-in user to the collection and queues nothing", :aggregate_failures do
      sign_in_as(user)

      get new_password_reset_path
      expect(response).to redirect_to(collection_path)
      11.times { ask }
      expect(response).to redirect_to(collection_path)
      expect(queued).to be_empty

      # None of those counted.
      delete session_path
      ask
      expect(queued).to eq([ user.id ])
    end

    describe "the limit on an address" do
      it "over the address limit answers as usual and queues nothing, known and unknown alike", :aggregate_failures do
        freeze_time

        { "ann@example.test" => user.id, "nobody@example.test" => nil }.each_with_index do |(email, id), index|
          clear_enqueued_jobs
          from = "198.51.100.#{index + 10}"

          [ email, email.upcase, " #{email.capitalize} " ].each { ask(it, from:) }
          expect(queued).to eq([ id ] * 3)

          ask(email, from:)
          expect(answer).to eq(accepted)
          ask(email.upcase, from: "203.0.113.7")
          expect(answer).to eq(accepted)
          expect(queued.size).to eq(3)

          ask("other#{index}@example.test", from:)
          expect(queued.size).to eq(4)
        end
      end

      it "lets an address ask again once its 15 minutes are over" do
        freeze_time
        4.times { ask }
        travel 16.minutes

        expect { ask }.to have_enqueued_job(PasswordReset::DeliveryJob)
      end

      it "allows an address 10 askings in 24 hours across windows", :aggregate_failures do
        freeze_time

        [ "ann@example.test", "nobody@example.test" ].each_with_index do |email, index|
          clear_enqueued_jobs
          from = "198.51.100.#{index + 10}"

          [ 3, 3, 3, 1 ].each do |count|
            count.times { ask(email, from:) }
            travel 16.minutes
          end
          expect(queued.size).to eq(10)

          ask(email.upcase, from:)
          expect(answer).to eq(accepted)
          expect(queued.size).to eq(10)

          ask("other#{index}@example.test", from:)
          expect(queued.size).to eq(11)
        end
      end

      it "answers an address over its limit with the same headers as an accepted one", :aggregate_failures do
        # Everything but the request's id and the cookie's encrypted value.
        headers = lambda do
          cookies_set = Array(response.headers["set-cookie"]).flat_map { it.split("\n") }.map { it.sub(/=[^;]*/, "=") }
          [ response.headers.to_h.except("x-request-id", "set-cookie"), cookies_set ]
        end
        3.times { ask }
        usual = headers.call

        ask

        expect(queued.size).to eq(3)
        expect(usual.last).not_to be_empty
        expect(headers.call).to eq(usual)
      end
    end

    describe "the limits that refuse" do
      def expect_refusal(email)
        expect(response).to have_http_status(:too_many_requests)
        expect(response.body).to include(refusal)
        expect(html.at_css("input#email_address")["value"]).to eq(email)
      end

      it "refuses the eleventh in 3 minutes", :aggregate_failures do
        freeze_time
        12.times { get new_password_reset_path, env: { "REMOTE_ADDR" => "198.51.100.1" } } # a GET counts for nothing
        ask_often(10)
        expect(queued.size).to eq(10)

        ask("ann@example.test")

        expect_refusal("ann@example.test")
        expect(queued.size).to eq(10)

        ask(from: "198.51.100.2")
        expect(answer).to eq(accepted)

        travel 4.minutes
        ask
        expect(answer).to eq(accepted)
      end

      it "refuses the twenty-first in an hour", :aggregate_failures do
        freeze_time
        ask_often(10)
        travel 4.minutes
        ask_often(10)
        expect(answer).to eq(accepted)
        expect(queued.size).to eq(20)

        travel 4.minutes
        ask("ann@example.test")

        expect_refusal("ann@example.test")
        expect(queued.size).to eq(20)

        travel 53.minutes
        ask
        expect(answer).to eq(accepted)
      end

      it "refuses the five hundred and first from everyone", :aggregate_failures do
        freeze_time
        50.times { |client| ask_often(10, from: "198.18.0.#{client + 1}") }
        expect(answer).to eq(accepted)
        expect(queued.size).to eq(500)

        ask("ann@example.test", from: "198.18.1.1")

        expect_refusal("ann@example.test")
        expect(queued.size).to eq(500)
      end
    end

    # Each leaves the address's count at nothing: a counted refusal would fill the 15-minute window, and nothing would queue.
    describe "a request a client or instance limit refuses does not count against the address" do
      def expect_the_address_untouched(from:)
        clear_enqueued_jobs
        3.times { ask(from:) }
        expect(queued).to eq([ user.id ] * 3)
      end

      def expect_three_refusals(from:)
        3.times do
          ask(from:)
          expect(response).to have_http_status(:too_many_requests)
        end
      end

      it "when the client's 3 minutes are full", :aggregate_failures do
        freeze_time
        ask_often(10)

        expect_three_refusals(from: "198.51.100.1")

        expect_the_address_untouched(from: "198.51.100.2")
      end

      it "when the client's hour is full", :aggregate_failures do
        freeze_time
        ask_often(10)
        travel 10.minutes
        ask_often(9)
        travel 40.minutes
        ask_often(1) # the twentieth, and the only one in its 3-minute window

        expect_three_refusals(from: "198.51.100.1")

        travel 11.minutes # the hour is over, and an address window opened by those three would not be
        expect_the_address_untouched(from: "198.51.100.1")
      end

      it "when the instance's hour is full", :aggregate_failures do
        freeze_time
        ask_often(1, from: "198.18.1.1")
        travel 50.minutes
        49.times { |client| ask_often(10, from: "198.18.0.#{client + 1}") }
        ask_often(9, from: "198.18.0.50")

        expect_three_refusals(from: "198.51.100.1")

        travel 11.minutes
        expect_the_address_untouched(from: "198.51.100.1")
      end
    end

    describe "who one client is" do
      it "counts an IPv6 /64 as one client", :aggregate_failures do
        10.times { ask(fresh_address, from: "2001:db8:1:2::#{it + 1}") }

        ask(from: "2001:db8:1:2:ffff:ffff:ffff:ffff")
        expect(response).to have_http_status(:too_many_requests)

        ask(from: "2001:db8:1:3::1")
        expect(answer).to eq(accepted)
      end

      it "reads an IPv4 address written as IPv6 as that IPv4 address", :aggregate_failures do
        ask_often(10, from: "::ffff:203.0.113.9")

        ask(from: "::ffff:203.0.113.10")
        expect(answer).to eq(accepted)

        ask(from: "203.0.113.9")
        expect(response).to have_http_status(:too_many_requests)
      end

      it "answers a client whose address doesn't parse", :aggregate_failures do
        ask(from: "not-an-address")

        expect(answer).to eq(accepted)
        expect(queued).to eq([ user.id ])
      end
    end

    it "states no run time", :aggregate_failures do
      run_time = -> { response.headers["x-runtime"] }

      get new_password_reset_path
      expect(run_time.call).to eq("0")

      4.times do
        ask
        expect(run_time.call).to eq("0")
      end

      ask_often(10)
      expect(response).to have_http_status(:too_many_requests)
      expect(run_time.call).to eq("0")

      # Elsewhere the header states the time, so the zeros above are the reset page's doing.
      get new_session_path
      expect(run_time.call).to match(/\A\d+\.\d+\z/)
    end

    it "refuses a submission without the forgery token", :aggregate_failures do
      ActionController::Base.allow_forgery_protection = true

      ask
      expect(response).to have_http_status(:unprocessable_content)
      expect(response.headers["x-runtime"]).to eq("0") # AC-4.10, on an answer the controller didn't render a page for
      expect(queued).to be_empty

      get new_password_reset_path
      post password_reset_path, params: { email_address: "ann@example.test",
        authenticity_token: html.at_css("input[name=authenticity_token]")["value"] }
      expect(queued).to eq([ user.id ])
    ensure
      ActionController::Base.allow_forgery_protection = false
    end

    it "fails alike for every address when the job cannot be queued", :aggregate_failures do
      allow(PasswordReset::DeliveryJob.queue_adapter).to receive(:enqueue)
        .and_raise(ActiveJob::EnqueueError, "the queue is busy")

      [ "ann@example.test", "nobody@example.test" ].each do |email|
        expect { ask(email) }.to raise_error(ActiveJob::EnqueueError, "the queue is busy")
      end
    end

    it "fails with an error, not a nil, when a callback stops the job being queued" do
      stopper = ->(_job) { throw :abort }
      PasswordReset::DeliveryJob.before_enqueue(&stopper)

      expect { ask }.to raise_error(ActiveJob::EnqueueError, "password reset job was not queued")
    ensure
      PasswordReset::DeliveryJob.skip_callback(:enqueue, :before, stopper)
    end

    # FR-2: the cache is a database, so a limit's key holds neither what was asked for nor a token.
    it "counts an asking under no readable address", :aggregate_failures do
      keys = []
      allow(Rails.application.config.x.sign_in_rate_limit_store).to receive(:increment)
        .and_wrap_original { |original, key, *rest, **options| keys << key and original.call(key, *rest, **options) }

      ask("Ann@Example.Test")

      expect(keys.grep(/address_/).size).to eq(2)
      expect(keys.grep(/ann@example|example\.test/i)).to be_empty
    end

    # A request the 15-minute limit refuses must not use up the day's count, so that limit is checked first.
    it "counts no asking the 15-minute limit refused towards the day's ten" do
      4.times do |window|
        travel 16.minutes unless window.zero?
        5.times { ask(from: "198.51.100.#{window + 1}") }
      end

      expect(queued.size).to eq(10)
    end

    it "builds the emailed link from the setting, whatever the request's Host header says", :aggregate_failures do
      host! "evil.example"
      ask
      expect(request.host).to eq("evil.example")

      perform_enqueued_jobs

      mail = ActionMailer::Base.deliveries.sole
      expect(mail.text_part.decoded[/\S+#token=\S+/]).to start_with("https://hoard.example.org/password_reset/edit#token=")
      expect(mail.text_part.decoded + mail.html_part.decoded).not_to include("evil.example")
    end

    it "is not stored, keeps no snapshot and loads nothing from elsewhere", :aggregate_failures do
      pages = [ -> { get new_password_reset_path }, -> { 11.times { ask(fresh_address) } } ]

      pages.each do |page|
        page.call

        expect(html.at_css("h1").text).to eq("Reset your password")
        expect(response.headers["cache-control"]).to include("no-store")
        expect(html.at_css("head meta[name=turbo-cache-control]")["content"]).to eq("no-cache")
        loaded = html.css("script[src], img[src], link[href]").map { it["src"] || it["href"] } +
          JSON.parse(html.at_css("script[type=importmap]").text).fetch("imports").values
        expect(loaded).not_to be_empty
        expect(loaded).to all(match(%r{\A/(?!/)}))
      end
    end

    it "goes to sign-up on an empty instance", :aggregate_failures do
      user.destroy!

      get new_password_reset_path

      expect(response).to redirect_to(new_registration_path)
      expect(response.headers["x-runtime"]).to eq("0")
    end
  end

  describe "with the feature off" do
    it "answers 404 and shows no link", :aggregate_failures do
      get new_password_reset_path
      expect(response).to have_http_status(:not_found)

      ask
      expect(response).to have_http_status(:not_found)
      expect(queued).to be_empty

      get new_session_path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Forgot your password?", new_password_reset_path)
    end
  end
end
