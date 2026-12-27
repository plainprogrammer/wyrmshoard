require "rails_helper"

# Spec 163 decisions 3 and 7: the printings and bands of the selection pane in a sitting's language.
RSpec.describe Scanner::Selection, type: :model do
  let(:identity) { create(:catalog_identity, name: "Lightning Bolt") }

  before { base_printings }

  def base_printings = [ mom_en, mom_ja, m10_en, m10_ja, masters_en ]
  def key = "f" * 32
  def mom_en = @mom_en ||= printing("mom", "123")
  def mom_ja = @mom_ja ||= printing("mom", "123", "ja")
  def m10_en = @m10_en ||= printing("m10", "146")
  def m10_ja = @m10_ja ||= printing("m10", "146", "ja")
  def masters_en = @masters_en ||= printing("2x2", "117")

  def released(code)
    { "lea" => Date.new(1993, 8, 5), "m10" => Date.new(2009, 7, 17), "2x2" => Date.new(2022, 7, 8), "mom" => Date.new(2023, 4, 21) }.fetch(code, Date.new(2020, 1, 1))
  end

  def printing(code, number, language = "en", identity: self.identity, kind: "card")
    set = Catalog::Set.find_by(code:) || create(:catalog_set, code:, name: code.upcase, released_on: released(code))
    create(:mtg_printing, entry: create(:catalog_entry, identity:, name: identity.name, set:, number:, language:, kind:)).entry
  end

  def candidate(entry, evidence = %i[collector_line], **rest)
    MTG::Reading::Candidate.new(entry:, evidence:, name_rank: 0, strong_name: false, **rest)
  end

  def reading(*candidates, read: nil, set: "mom", number: "123")
    instance_double(MTG::Reading, candidates:, finish_hint: nil, collector_line: Struct.new(:set_code, :number, :language).new(set, number, read))
  end

  def answer(*candidates, language:, **line) = described_class.for_reading(reading(*candidates, **line), key:, language:)

  def entries(selection) = selection.items.map(&:entry)

  def warning(sentence) = have_attributes(form: :warning, icon: :alert, sentence:)

  it "offers the twin, the row in the language, the evidence's band (AC-2.1)", :aggregate_failures do
    selection = answer(candidate(mom_en), language: "ja")
    expect(entries(selection)).to eq([ mom_ja, m10_ja ])
    expect([ selection.total, selection.match, selection.state, selection.language, selection.read ]).to eq([ 2, mom_ja, :collector_line, "ja", nil ])
    expect(selection.items.first.band.sentence).to eq("Matched by its collector line")
    expect(selection.items.map { it.band.sentence }.drop(1)).to eq([ "Not the printing that was read" ])
  end

  describe "a printing with no twin (AC-2.2)" do
    before { alpha_ja }

    # The oldest of the three; mom's, the newest, is neither expected answer.
    def alpha_ja = @alpha_ja ||= printing("lea", "161", "ja")

    def expect_guess_first(selection, expected)
      aggregate_failures do
        expect(selection.items.first.entry).to eq(expected)
        expect(selection.items.first.band.sentence).to eq("Printing not confirmed. Swipe to check.")
        expect(selection.state).to eq(:guess)
        expect(selection.total).to eq(3)
      end
    end

    it "offers the first in the language by the line's set, as a guess" do
      expect_guess_first(answer(candidate(masters_en), language: "ja", set: "m10", number: nil), m10_ja)
    end

    it "offers the first in the language by the shared artwork, as a guess" do
      art = "aaaaaaaa-0000-4000-8000-000000000001"
      MTG::Printing.find_by!(catalog_entry_id: alpha_ja.id).update!(illustration_id: art)
      shared = candidate(masters_en, %i[art], artwork_id: art, art_unique: true)
      expect_guess_first(answer(shared, language: "ja", set: nil, number: nil), alpha_ja)
    end
  end

  it "keeps the evidence's state with no printing", :aggregate_failures do
    selection = answer(candidate(mom_en), language: "de")
    expect(selection.items.first.entry).to eq(mom_en)
    expect([ selection.state, selection.items.first.state ]).to eq(%i[collector_line collector_line])
    expect(selection.items.first.band).to warning("No German printing of this card.")
    expect(selection.link_params).to include(match: mom_en.external_key, band: :collector_line)
  end

  describe "a retired printing (FR-2)" do
    def card(**) = described_class.for_card(identity:, match: mom_ja, state: "collector_line", key:, language: "ja", **)

    before { mom_ja.update!(retired_at: 1.day.ago) }

    it "is never its own twin: a searchable one in the language goes first", :aggregate_failures do
      selection = card
      expect(entries(selection)).to eq([ m10_ja ])
      expect(selection.state).to eq(:guess)
    end

    it "gives way to today's first, as a guess, with none in the language", :aggregate_failures do
      m10_ja.update!(retired_at: 1.day.ago)
      selection = card(set: "m10")
      expect(entries(selection)).to eq([ m10_en, mom_en, masters_en ])
      expect([ selection.total, selection.match, selection.state ]).to eq([ 3, m10_en, :guess ])
      expect(selection.link_params).to include(match: m10_en.external_key, band: :guess)
      expect(selection.items.first.band).to warning("No Japanese printing of this card.")
    end
  end

  # A token is not searchable, yet its collector line reads it (spec 163 Terms: its own twin, searchable or not).
  describe "a read printing that is not searchable, already in the sitting's language" do
    def soldier = @soldier ||= create(:catalog_identity, name: "Soldier")
    def token = @token ||= printing("tmom", "3", identity: soldier, kind: "token")
    def helix = @helix ||= printing("mom", "7", identity: create(:catalog_identity, name: "Lightning Helix"))

    def of_token(language) = answer(candidate(token), language:, read: "en", set: "tmom", number: "3")

    # A real reading never ranks a collector-line candidate behind an unsure one; the selection takes what it is given.
    def among_cards(language) = answer(candidate(helix, %i[name]), candidate(token, name_rank: 1), language:, read: "en")

    it "keeps its evidence band and rank in a printings row, with no note", :aggregate_failures do
      selection = of_token("en")
      expect(entries(selection)).to eq([ token ])
      expect([ selection.kind, selection.state, selection.items.first.rank ]).to eq([ :printings, :collector_line, 1 ])
      expect(selection.items.first.band.sentence).to eq("Matched by its collector line")
    end

    it "goes first, ahead of the card's searchable printings in the language", :aggregate_failures do
      other = printing("m10", "20", identity: soldier)
      selection = of_token("en")
      expect(entries(selection)).to eq([ token, other ])
      expect([ selection.match, selection.state, selection.items.first.rank ]).to eq([ token, :collector_line, 1 ])
    end

    it "keeps its evidence and rank in a row of possible cards, with no note", :aggregate_failures do
      printing("m10", "20", identity: soldier)
      selection = among_cards("en")
      item = selection.items.last
      expect([ selection.kind, item.entry, item.rank, item.state, item.notes ]).to eq([ :cards, token, 2, :collector_line, [] ])
    end

    it "still says there is no printing in a language it lacks", :aggregate_failures do
      expect(of_token("de").items.first.band).to warning("No German printing of this card.")
      expect(among_cards("de").items.last.notes).to eq([ "No German printing of this card.", "Read as English, not German." ])
    end

    describe "once retired" do
      before { token.update!(retired_at: 1.day.ago) }

      def card = described_class.for_card(identity: soldier, match: token, state: "collector_line", key:, language: "en")

      it "is not its own twin, with no other printing" do
        expect(card.items.first.band).to warning("No English printing of this card.")
      end

      it "is not its own twin, with a searchable one to offer instead", :aggregate_failures do
        other = printing("m10", "20", identity: soldier)
        expect(entries(card)).to eq([ other ])
        expect(card.state).to eq(:guess)
      end
    end
  end

  it "offers today's row with a warning for a card with no printing (AC-2.3)", :aggregate_failures do
    selection = answer(candidate(mom_en), language: "de", read: "en")
    expect(entries(selection)).to eq([ mom_en, masters_en, m10_en ])
    expect(selection.total).to eq(3)
    expect(selection.items.first.band).to warning("No German printing of this card.")
  end

  describe "a line that read another language (AC-2.4, AC-2.7)" do
    it "warns for English read in a Japanese sitting", :aggregate_failures do
      selection = answer(candidate(mom_en), language: "ja", read: "en")
      expect(selection.items.first.entry).to eq(mom_ja)
      expect(selection.items.first.band).to warning("Read as English, not Japanese. Check before you add.")
      expect([ selection.state, selection.read ]).to eq([ :collector_line, "en" ])
      expect(selection.link_params).to include(read: "en", band: :collector_line)
    end

    it "warns for Japanese read in an English sitting", :aggregate_failures do
      selection = answer(candidate(mom_ja), language: "en", read: "ja")
      expect(selection.items.first.entry).to eq(mom_en)
      expect(selection.items.first.band).to warning("Read as Japanese, not English. Check before you add.")
    end

    it "warns for a language the catalog lacks" do
      expect(answer(candidate(mom_en), language: "ja", read: "fr").items.first.band).to warning("Read as French, not Japanese. Check before you add.")
    end

    it "says nothing when the line read the sitting's language" do
      expect(answer(candidate(mom_ja), language: "ja", read: "ja").items.first.band.sentence).to eq("Matched by its collector line")
    end
  end

  describe "possible cards (AC-2.5)" do
    before { helix_en }

    def helix_en = @helix_en ||= printing("mom", "7", identity: create(:catalog_identity, name: "Lightning Helix"))

    def unsure(language:, read: "en") = answer(candidate(mom_en, %i[name]), candidate(helix_en, %i[name], name_rank: 1), language:, read:)

    it "maps each card and notes what holds", :aggregate_failures do
      selection = unsure(language: "ja")
      expect(selection.kind).to eq(:cards)
      expect(entries(selection)).to eq([ mom_ja, helix_en ])
      expect(selection.items.map(&:rank)).to eq([ 1, 2 ])
      expect(selection.items.map(&:notes)).to eq([ [ "Read as English, not Japanese." ], [ "No Japanese printing of this card.", "Read as English, not Japanese." ] ])
      expect(selection.items.map { it.band.sentence }.uniq).to eq([ "Not sure of this card. Check it against your capture." ])
      expect(selection.printings_params(selection.items.first)).to include(match: mom_ja.external_key, band: :guess, read: "en")
      expect(selection.printings_params(selection.items.last)).to include(match: helix_en.external_key, band: :guess, read: "en")
    end

    it "costs no query for a card's own address" do
      selection = unsure(language: "ja")
      expect(count_queries { selection.items.each { selection.printings_params(it) } }).to eq(0)
    end

    it "notes nothing for a card read in the sitting's language, or in none" do
      expect(unsure(language: "ja", read: nil).items.first.notes).to eq([])
    end

    it "hands on a guess for a printing with no twin, and the evidence's state with no printing", :aggregate_failures do
      second = candidate(masters_en, %i[collector_line])
      expect(answer(candidate(helix_en, %i[name]), second, language: "ja").items.map(&:state)).to eq(%i[guess guess])
      expect(answer(candidate(helix_en, %i[name]), second, language: "de").items.map(&:state)).to eq(%i[guess collector_line])
    end
  end

  it "applies the step to the match of one card (AC-2.6)", :aggregate_failures do
    selection = described_class.for_card(identity:, match: m10_en, state: "collector_line", key:, language: "ja")
    expect(entries(selection)).to eq([ m10_ja, mom_ja ])
    expect(selection.state).to eq(:collector_line)
    expect(selection.items.first.band.sentence).to eq("Matched by its collector line")
  end

  describe "with no language (AC-5.1, AC-5.2)" do
    # A line that can't answer `language`: asking it would raise.
    def silent(entry, evidence = %i[collector_line])
      instance_double(MTG::Reading, candidates: [ candidate(entry, evidence) ], finish_hint: nil, collector_line: Struct.new(:set_code, :number).new("mom", "123"))
    end

    it "is today's selection", :aggregate_failures do
      selection = described_class.for_reading(silent(mom_en), key:)
      expect(entries(selection)).to eq([ mom_en, masters_en, m10_en ])
      expect(selection.items.first.band.sentence).to eq("Matched by its collector line")
      expect(selection.items.map(&:notes)).to all(eq([]))
      expect([ selection.language, selection.read ]).to eq([ nil, nil ])
      expect(selection.link_params).not_to have_key(:read)
    end

    it "keeps a matched printing of another language first, English after it" do
      expect(entries(described_class.for_reading(silent(mom_ja), key:))).to eq([ mom_ja, mom_en, masters_en, m10_en ])
    end

    it "leaves a possible card as it was, with no notes and no read", :aggregate_failures do
      selection = described_class.for_reading(silent(mom_ja, %i[name]), key:)
      expect(entries(selection)).to eq([ mom_ja ])
      expect(selection.items.first.notes).to eq([])
      expect(selection.printings_params(selection.items.first)).not_to have_key(:read)
    end

    it "carries no read in a card's addresses" do
      expect(described_class.for_card(identity:, match: mom_en, state: "guess", key:, read: "ja").link_params).not_to have_key(:read)
    end
  end

  it "takes the same statements for 2 and 25 printings (AC-2.9)", :aggregate_failures do
    counts = [ 2, 25 ].map do |size|
      card = create(:catalog_identity, name: "Card #{size}")
      read = printing("e#{size}", "1", identity: card)
      size.times { |i| printing("j#{size}x#{i}", i.to_s, "ja", identity: card) }
      fresh = Catalog::Entry.find(read.id)
      selection = nil
      count = count_queries { selection = answer(candidate(fresh), language: "ja", read: "en").tap(&:link_params) }
      expect(selection.total).to eq(size)
      count
    end
    expect(counts.first).to be_positive
    expect(counts.last).to eq(counts.first)
  end
end
