# frozen_string_literal: true

require "net/http"
require "uri"

module EvsFetcher
  # Thin GET with a crawler UA and a retry budget sized for the shop's
  # CDN: evs.ee 503s whole windows under load (a crawl died on a 503 of
  # the sitemap itself), so the backoff runs a minute deep before the
  # fetch gives up.
  module Http
    USER_AGENT = "Mozilla/5.0 (relaton-data-evs crawler)".freeze
    RETRY_DELAYS = [2, 4, 8, 16, 30].freeze

    module_function

    def get(url)
      uri = URI(url)
      Net::HTTP.start(uri.host, uri.port, use_ssl: uri.scheme == "https") do |http|
        req = Net::HTTP::Get.new(uri)
        req["User-Agent"] = USER_AGENT
        RETRY_DELAYS.each_with_index do |delay, i|
          begin
            res = http.request(req)
            return res.body if res.is_a?(Net::HTTPSuccess)

            raise "HTTP #{res.code} for #{url}"
          rescue StandardError
            raise if i == RETRY_DELAYS.size - 1

            sleep delay
          end
        end
      end
    end
  end
end
