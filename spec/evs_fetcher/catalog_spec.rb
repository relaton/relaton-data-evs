# frozen_string_literal: true

require "spec_helper"

RSpec.describe EvsFetcher::Catalog do
  let(:shard_body) { File.read("spec/fixtures/sitemap-1.xml") }
  let(:index_body) do
    <<~XML
      <sitemapindex>
        <sitemap><loc>https://www.evs.ee/sitemap-1.xml</loc></sitemap>
        <sitemap><loc>https://www.evs.ee/sitemap-2.xml</loc></sitemap>
      </sitemapindex>
    XML
  end

  before do
    allow(EvsFetcher::Http).to receive(:get).and_call_original
    allow(EvsFetcher::Http).to receive(:get)
      .with("https://www.evs.ee/sitemap.xml").and_return(index_body)
    allow(EvsFetcher::Http).to receive(:get)
      .with("https://www.evs.ee/sitemap-1.xml").and_return(shard_body)
  end

  it "lists the shard documents of the sitemap index" do
    expect(described_class.shards).to eq(
      %w[https://www.evs.ee/sitemap-1.xml https://www.evs.ee/sitemap-2.xml],
    )
  end

  it "takes the English page from the xhtml alternate when the loc is Estonian" do
    urls = described_class.parse_shard(shard_body)
    expect(urls).to include(
      ["https://www.evs.ee/en/evs-en-18216-2026", "2026-12-05", "evs-en-18216-2026"],
      ["https://www.evs.ee/en/evs-922-2019", nil, "evs-922-2019"],
    )
  end

  it "skips shop chrome and non-product pages" do
    urls = described_class.parse_shard(shard_body)
    expect(urls.map(&:first)).not_to include("https://www.evs.ee/en", "https://www.evs.ee/en/cart")
  end

  it "lists a publication once, with its newest lastmod" do
    urls = described_class.urls(shard: 1)
    entry = urls.find { |url, _, _| url.end_with?("evs-en-18216-2026") }
    expect(entry).to eq(["https://www.evs.ee/en/evs-en-18216-2026", "2026-12-05", "evs-en-18216-2026"])
    expect(urls.length).to eq(2)
  end
end
