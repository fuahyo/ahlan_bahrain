# frozen_string_literal: true

module ReqHeaders
  API_HEADERS = {
    'Accept' => 'application/json',
    'Accept-Encoding' => 'gzip',
    'Connection' => 'Keep-Alive',
    'Content-Type' => 'application/x-www-form-urlencoded',
    'User-Agent' => 'okhttp/5.3.2',
  }.freeze
end

module URLs
  API_BASE = 'https://release.ahlanapp.com/api'
  WEB_BASE = 'https://ahlanapp.com'
end
