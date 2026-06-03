# frozen_string_literal: true

require './lib/headers'
require './lib/ahlan_api'

vars = page['vars'] || {}
page_kind = vars['page_kind'] || 'store_list'
data = AhlanApi.parse_json(content)

if data.nil?
  warn "[LISTINGS] JSON parse failed url=#{page['url']}"
else
  resp = AhlanApi.response_body(data) || {}
  open_stores = Array(resp['open_store_list'])
  closed_stores = Array(resp['closed_store_list'])
  closed_outlet_ids = closed_stores.map { |s| s['outlets_id'] }.compact
  all_stores = open_stores + closed_stores

  restaurants = all_stores.select do |store|
    store.is_a?(Hash) && store['vendor_type'].to_i == AhlanApi::RESTAURANT_VENDOR_TYPE
  end

  warn "[LISTINGS] zone_zid=#{vars['zone_zid']} open=#{open_stores.length} closed=#{closed_stores.length} restaurants=#{restaurants.length}"

  location_id = vars['zone_zid']

  restaurants.each_with_index do |store, idx|
    outlet_id = store['outlets_id']
    next if outlet_id.nil?

    from_closed_list = closed_outlet_ids.include?(outlet_id)
    rank = store['ranking'] || (idx + 1)

    pages << {
      url: AhlanApi.store_info_url,
      page_type: 'restaurant_details',
      method: 'POST',
      headers: ReqHeaders::API_HEADERS,
      body: AhlanApi.store_info_body(outlet_id: outlet_id, location_id: location_id),
      priority: 80,
      vars: {
        outlet_id: outlet_id,
        vendors_id: store['vendors_id'],
        location_id: location_id,
        zone_name: vars['zone_name'],
        zone_zid: vars['zone_zid'],
        rank_in_listing: rank,
        listing_name: store['outlets_name'],
        listing_url_index: store['url_index'],
        listing_lat: store['latitude'],
        listing_long: store['longitude'],
        listing_cuisine: store['cuisine_name'],
        listing_rating: store['average_rating'],
        listing_delivers: AhlanApi.delivers?(store['delivery_pickup_support']),
        listing_open_restaurant: store['open_restaurant'],
        from_closed_list: from_closed_list,
        listing_icons: store['icons'],
      },
    }
  end
end

save_pages(pages) if pages.length > 99 rescue nil
