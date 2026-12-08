# frozen_string_literal: true

require "spec_helper"
require "tmpdir"

RSpec.describe EvsFetcher::Build do
  let(:dir) { Dir.mktmpdir }
  let(:store) { EvsFetcher::YamlStore.new(dir) }
  let(:url) { "https://www.evs.ee/en/evs-en-18216-2026" }
  let(:slug) { "evs-en-18216-2026" }
  let(:page_html) { File.read("spec/fixtures/evs-en-18216-2026.html") }
  let(:serve_page) { { body: page_html, headers: { "Content-Type" => "text/html" } } }

  def record
    Relaton::Evs::Item.from_yaml(File.read(store.path_for(slug)))
  end

  it "fetches the page, parses it through the gem, and stores the record under its slug" do
    stub_request(:get, url).to_return(serve_page)

    written = described_class.run(store: store, urls: [[url, "2026-11-20", slug]], delay: 0)

    expect(written).to eq(1)
    expect(record.docidentifier.find(&:primary).content).to eq("EVS-EN 18216:2026")
    expect(record.source.first.content).to eq(url)
    expect(record.ext.flavor).to eq("evs")
  end

  it "skips a page whose record was fetched on or after its lastmod, without requesting it" do
    store.write(slug, "fetched: 2026-11-20\n")
    # Any request would be served an error and warned about; none may happen.
    stub_request(:get, url).to_return(status: 500)

    expect do
      described_class.run(store: store, urls: [[url, "2026-11-20", slug]], delay: 0)
    end.not_to output(/Error processing/).to_stderr
    expect(described_class.run(store: store, urls: [[url, "2026-11-20", slug]], delay: 0)).to eq(0)
  end

  it "re-fetches a page the sitemap says changed since the record was fetched" do
    store.write(slug, "fetched: 2026-11-01\n")
    stub_request(:get, url).to_return(serve_page)

    expect(described_class.run(store: store, urls: [[url, "2026-11-20", slug]], delay: 0)).to eq(1)
    expect(record.docidentifier.find(&:primary).content).to eq("EVS-EN 18216:2026")
  end

  it "keeps a page without a lastmod when a record exists, and fetches it when none does" do
    stub_request(:get, url).to_return(serve_page)

    expect(described_class.run(store: store, urls: [[url, nil, slug]], delay: 0)).to eq(1)
    expect(described_class.run(store: store, urls: [[url, nil, slug]], delay: 0)).to eq(0)
  end

  it "warns and moves on when the page is missing" do
    stub_request(:get, url).to_return(status: 404)

    expect do
      described_class.run(store: store, urls: [[url, "2026-11-20", slug]], delay: 0)
    end.to output(/Error processing #{url}/).to_stderr
    expect(store.exist?(slug)).to be(false)
  end

  it "does not store a page that yields no docidentifier" do
    stub_request(:get, url).to_return(body: "<html><body><p>Not a product page</p></body></html>")

    expect(described_class.run(store: store, urls: [[url, "2026-11-20", slug]], delay: 0)).to eq(0)
    expect(store.exist?(slug)).to be(false)
  end

  # The catalogue carries non-publication pages (newsletter issues,
  # committee registrations, news posts): no product title, no ICS, and a
  # heading a consumer cannot key on. They are warned about and skipped;
  # a page WITH product data stays even when its id is unparseable (the
  # EVS-ETS grammar gap).
  it "skips a headline-only page" do
    news = "<html><body><h1>EVS Teataja jaanuarikuu 2026 esimene number on ilmumisas</h1></body></html>"
    stub_request(:get, url).to_return(body: news, headers: { "Content-Type" => "text/html" })

    expect do
      described_class.run(store: store, urls: [[url, "2026-11-20", slug]], delay: 0)
    end.to output(/not a publication/).to_stderr
    expect(store.exist?(slug)).to be(false)
  end

  it "keeps a page with product data whose identifier is unparseable" do
    unparseable = page_html.sub(/<h1 itemprop="name"[^>]*>.*?<\/h1>/m,
                                "<h1>EVS/TS 1992-1-2:2006</h1>")
    stub_request(:get, url).to_return(body: unparseable, headers: { "Content-Type" => "text/html" })

    expect do
      described_class.run(store: store, urls: [[url, "2026-11-20", slug]], delay: 0)
    end.to output(/keeping/).to_stderr
    expect(store.exist?(slug)).to be(true)
  end

  it "caps a run at the page limit" do
    stub_request(:get, url).to_return(serve_page)
    other_url = "https://www.evs.ee/en/evs-922-2019"
    stub_request(:get, other_url).to_return(serve_page)
    stub_const("EvsFetcher::Build::MAX_PAGES_PER_RUN", 1)

    urls = [[url, "2026-11-20", slug], [other_url, "2026-11-20", "evs-922-2019"]]
    expect(described_class.run(store: store, urls: urls, delay: 0)).to eq(1)
    expect(store.exist?("evs-922-2019")).to be(false)
  end
end
