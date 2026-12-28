require "rails_helper"

# The "Check your email" page and "Send again" (spec 175): what they answer, what they queue and their limits.
RSpec.describe "Asking for the confirmation message again", type: :request do
  include ActiveJob::TestHelper

  let!(:waiting) { create(:user, :unconfirmed, email_address: "ann@example.test") }
  let(:notice) { "If that address can be used, we've sent it again." }
  let(:refusal) { "Too many attempts. Try again later." }

  # One "Send again". Clients are told apart by address; none here is a trusted proxy's.
  def ask(email = "ann@example.test", from: "198.51.100.1")
    post email_confirmation_path, params: { email_address: email }, env: { "REMOTE_ADDR" => from }
  end

  # An address nobody has, so only the client's and the instance's limits can refuse it.
  def fresh_address = "person#{SecureRandom.hex(6)}@example.test"

  def ask_often(times, from: "198.51.100.1") = times.times { ask(fresh_address, from:) }

  # The kind and the user id of each queued message job, in order.
  def queued = enqueued_jobs.select { it["job_class"] == "EmailConfirmation::DeliveryJob" }.map { it[:args].first(2) }

  def html = Nokogiri::HTML5(response.body)

  def answer = [ response.status, response.location, flash[:notice] ]

  def accepted = [ 303, email_confirmation_url, notice ]

  def run_time = response.headers["x-runtime"]

  def expect_refusal(email)
    expect(response).to have_http_status(:too_many_requests)
    expect(response.body).to include(refusal)
    expect(html.at_css("input#email_address")["value"]).to eq(email)
  end

  it "is a 404 when not hosted", :aggregate_failures, :password_reset do
    get email_confirmation_path
    expect(response).to have_http_status(:not_found)
    expect(run_time).to eq("0")

    ask
    expect(response).to have_http_status(:not_found)
    expect(run_time).to eq("0")
    expect(queued).to be_empty
  end

  describe "when hosted and able to send", :hosted, :password_reset do
    it "shows the page", :aggregate_failures do
      get email_confirmation_path

      expect(response).to have_http_status(:ok)
      main = html.at_css("main.c-auth")
      expect(main.at_css("h1.c-pagehead__title").text).to eq("Check your email")
      expect(main.css("> p").map { it.text.squish }).to eq([
        "If that address can be used, we've sent a message to it. Open the link in it to finish. It works for 24 hours.",
        "Nothing arrived? Enter your email to send it again."
      ])
      expect(main.at_css("label.c-field__label").text).to eq("Email")
      field = main.at_css("input#email_address")
      expect([ field["type"], field["autocomplete"] ]).to eq([ "email", "username" ])
      expect(main.at_css("input[type=submit]")["value"]).to eq("Send again")
      expect(main.at_css("form")["action"]).to eq(email_confirmation_path)
      expect(response.headers["cache-control"]).to include("no-store")
      expect(html.at_css("head meta[name=turbo-cache-control]")["content"]).to eq("no-cache")
    end

    it "sends a signed-in user to the collection, queuing and counting nothing", :aggregate_failures do
      sign_in_as(create(:user))

      get email_confirmation_path
      expect([ response.status, response.location ]).to eq([ 303, collection_url ])

      11.times { ask }
      expect([ response.status, response.location ]).to eq([ 303, collection_url ])
      expect(queued).to be_empty

      delete session_path
      ask
      expect(queued).to eq([ [ "confirmation", waiting.id ] ])
    end

    it "queues one job whichever the address is", :aggregate_failures do
      confirmed = create(:user, email_address: "bo@example.test")
      {
        "ann@example.test" => [ "confirmation", waiting.id ],
        "  BO@Example.TEST " => [ "registered", confirmed.id ],
        "nobody@example.test" => [ "confirmation", nil ],
        [ "ann@example.test" ] => [ "confirmation", nil ], # handed to the lookup as it is, a list would find the user
        { "a" => "ann@example.test" } => [ "confirmation", nil ]
      }.each do |email, job|
        clear_enqueued_jobs

        ask(email)

        expect(answer).to eq(accepted), email.inspect
        expect(queued).to eq([ job ]), email.inspect
      end

      follow_redirect!
      expect(html.at_css("body").text).to include(notice)
    end

    it "limits a client to 10 in 3 minutes", :aggregate_failures do
      freeze_time
      ask_often(10)
      expect(answer).to eq(accepted)

      ask
      expect_refusal("ann@example.test")
      expect(queued.size).to eq(10)

      ask(from: "198.51.100.2")
      expect(answer).to eq(accepted)
    end

    it "limits a client to 20 in an hour", :aggregate_failures do
      freeze_time
      ask_often(10)
      travel 4.minutes
      ask_often(10)
      expect(answer).to eq(accepted)
      expect(queued.size).to eq(20)

      travel 4.minutes
      ask
      expect_refusal("ann@example.test")
      expect(queued.size).to eq(20)

      travel 53.minutes
      ask
      expect(answer).to eq(accepted)
    end

    # The client's refusals come first and count nothing for the instance, or the two hundred would not all be taken.
    it "limits the instance", :aggregate_failures do
      freeze_time
      ask_often(15, from: "198.18.0.1")
      expect(response).to have_http_status(:too_many_requests)

      (2..20).each { ask_often(10, from: "198.18.0.#{it}") }
      expect(answer).to eq(accepted)
      expect(queued.size).to eq(200)

      ask(from: "198.18.1.1")
      expect_refusal("ann@example.test")
      expect(queued.size).to eq(200)

      travel 61.minutes
      ask(from: "198.18.1.1")
      expect(answer).to eq(accepted)
    end

    it "limits an address quietly", :aggregate_failures do
      freeze_time
      [ "ann@example.test", "ANN@Example.TEST", " Ann@example.test " ].each { ask(it) }
      expect(queued.size).to eq(3)

      ask
      expect(answer).to eq(accepted)
      ask("ann@example.test", from: "203.0.113.7")
      expect(answer).to eq(accepted)
      expect(queued.size).to eq(3)

      ask("other@example.test")
      expect(queued.size).to eq(4)

      travel 16.minutes
      expect { ask }.to have_enqueued_job(EmailConfirmation::DeliveryJob)
    end

    # What the 15-minute limit refuses is not counted towards the day's, so that limit is declared first.
    it "limits an address over a day", :aggregate_failures do
      freeze_time
      4.times do |window|
        travel 16.minutes unless window.zero?
        5.times { ask(from: "198.51.100.#{window + 1}") }
      end
      expect(answer).to eq(accepted)
      expect(queued.size).to eq(10) # the tenth was queued

      travel 16.minutes
      ask
      expect(answer).to eq(accepted)
      expect(queued.size).to eq(10) # the eleventh was not

      ask("other@example.test")
      expect(queued.size).to eq(11)
    end

    it "counts nothing against an address for a request the client's limit refuses", :aggregate_failures do
      freeze_time
      ask_often(10)
      3.times { ask }
      expect(response).to have_http_status(:too_many_requests)
      clear_enqueued_jobs

      3.times { ask(from: "198.51.100.2") }
      expect(queued).to eq([ [ "confirmation", waiting.id ] ] * 3)
    end

    it "counts IPv6 addresses of one /64 as one client", :aggregate_failures do
      10.times { ask(fresh_address, from: "2001:db8:1:2::#{it + 1}") }

      ask(from: "2001:db8:1:2:ffff:ffff:ffff:ffff")
      expect(response).to have_http_status(:too_many_requests)

      ask(from: "2001:db8:1:3::1")
      expect(answer).to eq(accepted)
    end

    it "counts an address with and without a plus tag as one", :aggregate_failures do
      [ "ann@example.test", "ann+a@example.test", "ANN+b@example.test" ].each { ask(it) }
      expect(queued.size).to eq(3)

      ask("ann+c+d@example.test")
      expect(answer).to eq(accepted)
      ask
      expect(queued.size).to eq(3)

      ask("+ann@example.test") # a "+" that starts the local part is no tag
      expect(queued.size).to eq(4)
    end

    it "counts under no readable address", :aggregate_failures do
      keys = []
      allow(Rails.application.config.x.sign_in_rate_limit_store).to receive(:increment)
        .and_wrap_original { |original, key, *rest, **options| keys << key and original.call(key, *rest, **options) }

      ask("Ann@Example.Test")

      expect(keys.grep(/email_confirmation_address:(burst|daily):\h{64}\z/).size).to eq(2)
      expect(keys.grep(/ann@example|example\.test/i)).to be_empty
    end

    it "states no run time", :aggregate_failures do
      get email_confirmation_path
      expect(run_time).to eq("0")

      ask
      expect(run_time).to eq("0")

      ask_often(10)
      expect(response).to have_http_status(:too_many_requests)
      expect(run_time).to eq("0")

      # Elsewhere the header states the time, so the zeros above are this page's doing.
      get new_session_path
      expect(run_time).to match(/\A\d+\.\d+\z/)
    end

    it "states no run time for a refused forgery token, which queues nothing", :aggregate_failures do
      ActionController::Base.allow_forgery_protection = true

      ask
      expect(response).to have_http_status(:unprocessable_content)
      expect(run_time).to eq("0")
      expect(queued).to be_empty

      get email_confirmation_path
      post email_confirmation_path, params: { email_address: "ann@example.test",
        authenticity_token: html.at_css("input[name=authenticity_token]")["value"] }
      expect(queued).to eq([ [ "confirmation", waiting.id ] ])
    ensure
      ActionController::Base.allow_forgery_protection = false
    end
  end

  describe "when hosted and unable to send", :hosted do
    it "says it can't send and queues nothing", :aggregate_failures do
      get email_confirmation_path

      expect(response).to have_http_status(:ok)
      main = html.at_css("main.c-auth")
      expect(main.css("> p").map { it.text.squish }).to eq([ "This instance can't send mail right now. Try again later." ])
      expect(main.at_css("form")).to be_nil

      # Sent back before any limit, however often.
      12.times { ask }
      expect([ response.status, response.location ]).to eq([ 303, email_confirmation_url ])
      expect(queued).to be_empty
    end
  end
end
