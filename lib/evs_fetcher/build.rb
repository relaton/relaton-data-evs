# frozen_string_literal: true

require "mechanize"
require "relaton/evs"

module EvsFetcher
  # Crawls the catalogue into data/*.yaml, one file per sitemap slug. All
  # page parsing is delegated to Relaton::Evs::Scraper.parse_doc — the
  # fetcher only enumerates, paces, persists, and warns-and-skips on a page
  # that fails to build an item. A page it cannot parse is never fatal to
  # the crawl.
  module Build
    # The shop's pace. A full catalogue is tens of thousands of pages; the
    # delay keeps the crawl polite and is the first knob for a faster
    # partial crawl.
    DEFAULT_DELAY = 0.4
    MAX_PAGES_PER_RUN = Integer(ENV.fetch("EVS_MAX_PAGES", "0"), 10)

    module_function

    # @param store [YamlStore]
    # @param urls [Array<[String, String, nil]>>] [url, lastmod, slug]
    # @param delay [Float] seconds between page requests
    # @param force [Boolean] re-fetch pages already on disk
    # @return [Integer] the number of files written
    def run(store:, urls: Catalog.urls, delay: DEFAULT_DELAY, force: false)
      agent = Mechanize.new.tap { |a| a.user_agent_alias = "Mac Safari" }
      written = 0
      urls.each do |url, lastmod, slug|
        if !force && fresh?(store, slug, lastmod)
          next
        end

        item = Relaton::Evs::Scraper.parse_doc(agent.get(url), url: url)
        docid = item.docidentifier.find(&:primary) || item.docidentifier.first
        # The catalogue carries non-publication pages whose heading becomes
        # a "docidentifier": newsletter issues ("Ilmunud on EVS Teataja …"),
        # committee registrations, news posts. A record the pubid grammar
        # cannot parse AND that lacks the product regions (no title, no
        # ICS) is invisible to every consumer downstream and only pollutes
        # the corpus — warn and skip it. A page with product data stays
        # even when its id is unparseable: the grammar's gaps (EVS-ETS
        # adoptions, EVS/TS) are reported, not a reason to drop real
        # standards.
        begin
          Relaton::Evs::Bibliography.parse docid&.content
        rescue Pubid::Errors::Error, TypeError => e
          if item.title.empty? || Array(item.ext&.ics).empty?
            warn "skipping #{url}: not a publication (#{docid&.content.inspect}: #{e.message})"
            next
          end
          warn "keeping #{url}: unparseable identifier, but the page carries product data"
        end

        store.write(slug, item.to_yaml)
        written += 1
        warn "fetched #{slug}" if ENV["DEBUG"]
        break if MAX_PAGES_PER_RUN.positive? && written >= MAX_PAGES_PER_RUN

      rescue StandardError => e
        warn "Error processing #{url}: #{e.class}: #{e.message}"
      ensure
        sleep delay
      end
      written
    end

    # A page is fresh when its record was fetched on or after the day the
    # sitemap says it last changed; a page without a lastmod is re-fetched
    # only when force is set or no record exists.
    def fresh?(store, slug, lastmod)
      return false unless store.exist?(slug)

      fetched = store.fetched_on(slug)
      return false unless fetched

      changed = lastmod && Date.parse(lastmod)
      changed ? fetched >= changed : true
    end
  end
end
