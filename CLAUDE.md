# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

relaton-data-evs crawls the EVS catalogue (https://www.evs.ee) into `data/*.yaml`
Relaton records, builds the two index flavours over them, and publishes the
machine index on GitHub Pages — the relaton#206 shape (manifest + per-query
shards served by the shared `relaton/support` data-deploy workflow).

## Architecture

- `lib/evs_fetcher.rb` — the fetcher. `Catalog` enumerates the catalogue from
  the shop's sitemap (seven shards; each publication's English page is an
  `xhtml:link` alternate of the Estonian `<loc>`, listed once per language
  block, so entries are de-duplicated by URL with the newest `lastmod`).
  `Build` fetches each page once and hands it to `Relaton::Evs::Scraper.parse_doc`
  (in the relaton gem) — the fetcher only enumerates, paces, persists, and
  warns-and-skips on a page that fails to build an item. The printed
  identifier is read off the page; the slug is NOT inverted into a reference
  (versions like `V5.2.1` and amendment suffixes like `+AC:2010` do not
  survive the slug's character collapsing). `Indexer` builds index-v1 (string
  docid) and index-v2 (structured `Pubid::Evs`) in one pass over
  `data/*.yaml`, then zips each.
- `crawler.rb` — the entry point the shared crawler workflow runs; it commits
  `index*.yaml` / `index*.zip`. Flags: `--force` (re-fetch everything),
  `--limit N`, `--shard N` (one sitemap shard), `--reindex` (skip the crawl).
- `check_data.rb` — round-trip validator over `data/` (run by check-index.yml
  before publish).
- `.github/workflows/` — Cimas-synced fleet templates: `crawler.yml` (daily
  14:00 UTC + dispatch), `deploy.yml` (publishes Pages after a crawl),
  `check-index.yml` (PR-time build, no Pages), `keep-alive.yml`,
  `api-relaton-dispatch.yml`. Per-repo branding lives in relaton/support's
  `data-index/configs.yml` — never in these files.

## Crawl budget

The catalogue is about 34,000 pages at roughly 2.5 seconds each (the shop
answers slowly; the 0.4 s politeness delay is the smaller part), so a full
first crawl is about a day of fetching. The shared crawler workflow commits
only after the fetch command returns and a job may run six hours, so the
first crawl runs one sitemap shard per dispatch (`--shard 1` … `--shard 7`,
4,800–6,600 pages each, three to five hours); afterwards the daily crawl
fetches only the pages whose `lastmod` moved.
