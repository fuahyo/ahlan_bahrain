# frozen_string_literal: true

require './lib/headers'
require './lib/ahlan_api'

# Bootstrap: six_in_one_guest -> zones -> store_list_guest per zone (pickup, restaurants only).
pages << {
  url: AhlanApi.six_in_one_url,
  page_type: 'listings',
  method: 'POST',
  headers: ReqHeaders::API_HEADERS,
  body: AhlanApi.six_in_one_body,
  priority: 100,
  vars: {
    page_kind: 'bootstrap',
  },
}
