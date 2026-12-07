#!/usr/bin/env ruby
# frozen_string_literal: true

# Crawler entry point (the relaton/support workflow runs `bundle exec ruby
# crawler.rb`, then commits the index*.yaml / index*.zip it produces).
#
# Crawls the catalogue into data/ first, then indexes what was written.
#
#   --force        re-fetch every page, not only the ones the sitemap says
#                  changed since their record was fetched
#   --limit N      fetch at most N pages this run (a partial crawl; the
#                  index still covers everything on disk)
#   --shard N      crawl only sitemap shard N (1-based; a partial crawl)
#   --reindex      skip the crawl, rebuild the indexes over data/

require "bundler/setup"
require "optparse"
$LOAD_PATH.unshift File.expand_path("lib", __dir__)
require "evs_fetcher"

INDEX_V1 = "index-v1.yaml"
INDEX_V2 = "index-v2.yaml"

options = { force: false, limit: nil, shard: nil, reindex: false }
OptionParser.new do |o|
  o.on("--force") { options[:force] = true }
  o.on("--limit N", Integer) { |n| options[:limit] = n }
  o.on("--shard N", Integer) { |n| options[:shard] = n }
  o.on("--reindex") { options[:reindex] = true }
end.parse!(ARGV)

unless options[:reindex]
  urls = EvsFetcher::Catalog.urls(shard: options[:shard])
  urls = urls.first(options[:limit]) if options[:limit]
  store = EvsFetcher::YamlStore.new("data")
  written = EvsFetcher::Build.run(store: store, urls: urls, force: options[:force])
  warn "crawled #{written} of #{urls.length} pages" unless written.zero?
end

EvsFetcher::Indexer.build(
  data_dir: "data",
  index_file: INDEX_V1,
  index_v2_file: INDEX_V2,
)
EvsFetcher::Indexer.zip(INDEX_V1, INDEX_V2)
