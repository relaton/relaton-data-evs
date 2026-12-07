# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe EvsFetcher::YamlStore do
  let(:dir) { Dir.mktmpdir }
  let(:store) { described_class.new(dir) }

  it "writes and reads a record" do
    store.write("evs-en-18216-2026", "fetched: 2026-12-08\n")
    expect(store.read("evs-en-18216-2026")).to eq("fetched" => Date.new(2026, 12, 8))
  end

  it "does not overwrite an existing record unless asked" do
    store.write("a", "fetched: 2026-12-01\n")
    expect(store.write("a", "fetched: 2026-12-08\n", overwrite: false)).to be(false)
    expect(store.fetched_on("a")).to eq(Date.new(2026, 12, 1))
  end

  it "reports the fetched date, and nil when absent or unreadable" do
    expect(store.fetched_on("missing")).to be_nil
    store.write("broken", "fetched: [unterminated\n")
    expect(store.fetched_on("broken")).to be_nil
  end
end
