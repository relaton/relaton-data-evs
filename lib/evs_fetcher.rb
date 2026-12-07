# frozen_string_literal: true

# EvsFetcher crawls the EVS catalogue (https://www.evs.ee) into data/*.yaml
# Relaton records and builds the two index flavours over them.
#
#   * Catalog — the shop's sitemap: every English product page with its
#     lastmod (the one complete inventory of the catalogue; the shop search
#     is client-rendered and there is no listing markup).
#   * Build — fetches each page once and hands it to
#     Relaton::Evs::Scraper.parse_doc; a page whose record was fetched on
#     or after its sitemap lastmod is skipped, so a crawl resumes and the
#     daily run re-fetches only what changed.
#   * Indexer — index-v1 (string docid) and index-v2 (structured
#     Pubid::Evs) in one pass over data/*.yaml, each zipped.

require "evs_fetcher/catalog"
require "evs_fetcher/http"
require "evs_fetcher/yaml_store"
require "evs_fetcher/build"
require "evs_fetcher/indexer"
