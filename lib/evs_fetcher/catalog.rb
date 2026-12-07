# frozen_string_literal: true

require "evs_fetcher/http"

module EvsFetcher
  # Enumerates the EVS catalogue from the shop's sitemap. evs.ee has no
  # search endpoint and no listing markup (the shop search is
  # client-rendered), but it publishes a sitemap index whose shards list
  # every product page with a <lastmod> per URL — the one complete,
  # machine-readable inventory of the catalogue.
  #
  # Only the English product pages are selected (`/en/evs-…`): the `/et/`
  # pages are the same publications in Estonian (the gem's slug derives the
  # locale from the language suffix), and the remaining sitemap URLs are
  # shop chrome (categories, cart, news).
  module Catalog
    DOMAIN = "https://www.evs.ee".freeze
    SITEMAP_INDEX = "#{DOMAIN}/sitemap.xml".freeze
    PRODUCT_URL = %r{\A#{DOMAIN}/en/evs-}.freeze
    # A sitemap <url> entry. The loc is the Estonian page; the English one
    # rides an xhtml:link alternate (some entries list it as the loc).
    URL_BLOCK = %r{<url>(.*?)</url>}m.freeze
    LASTMOD = %r{<lastmod>([^<]+)</lastmod>}.freeze
    LOC = %r{<loc>([^<]+)</loc>}.freeze
    XHTML_HREF = %r{href="([^"]+)"}.freeze
    SHARD_LOC = %r{<loc>([^<]+sitemap-\d+\.xml)</loc>}.freeze

    module_function

    # @param shard [Integer, nil] crawl only the sitemap shard with this
    #   1-based index (a partial crawl)
    # @return [Array<[String, String, nil]>] [url, lastmod, slug] per English
    #   product page, in sitemap order
    def urls(shard: nil)
      list = shard ? [shards[shard - 1]].compact : shards
      # A publication is listed once per language block pointing at the same
      # English page; keep one entry per URL with the newest lastmod.
      list.flat_map { |s| parse_shard Http.get(s) }
          .group_by(&:first)
          .map { |url, entries| [url, entries.map { |_u, mod, _s| mod }.compact.max, entries.first.last] }
    end

    # @return [Array<String>] the shard document URLs of the sitemap index
    def shards
      Http.get(SITEMAP_INDEX).scan(SHARD_LOC).flatten.map(&:strip)
    end

    def parse_shard(body)
      body.scan(URL_BLOCK).flatten.filter_map do |block|
        lastmod = block[LASTMOD, 1]&.strip
        candidates = block.scan(LOC).flatten + block.scan(XHTML_HREF).flatten
        url = candidates.map(&:strip).find { |u| u.match?(PRODUCT_URL) }
        next unless url

        [url, lastmod, slug_of(url)]
      end
    end

    # "https://www.evs.ee/en/evs-en-18216-2026" → "evs-en-18216-2026"
    def slug_of(url)
      url.delete_prefix("#{DOMAIN}/en/").delete_suffix("/")
    end
  end
end
