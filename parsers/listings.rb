# frozen_string_literal: true

require './lib/headers'
require './lib/ahlan_api'

vars = page['vars'] || {}
page_kind = vars['page_kind'] || 'store_list'
data = AhlanApi.parse_json(content)

if data.nil?
  warn "[LISTINGS] JSON parse failed url=#{page['url']}"
elsif page_kind == 'bootstrap'
  zones = Array(data['zones']).select { |z| z.is_a?(Hash) && z['zid'] }
  max_zones = ENV['AHLAN_MAX_ZONES'].to_i
  zones = zones.first(max_zones) if max_zones.positive?

  warn "[LISTINGS] bootstrap zones=#{zones.length}"

  zones.each do |zone|
    zid = zone['zid']
    pages << {
      url: AhlanApi.store_list_url,
      page_type: 'listings',
      method: 'POST',
      headers: ReqHeaders::API_HEADERS,
      body: AhlanApi.store_list_body(zid),
      priority: 90,
      vars: {
        page_kind: 'store_list',
        zone_zid: zid,
        zone_name: zone['zone_name'],
        retry_count: 0,
        fallback_zids: ENV.fetch('AHLAN_LISTING_FALLBACK_ZIDS', '1205,1208').split(',').map(&:strip).reject(&:empty?),
      },
    }
  end
elsif AhlanApi.listing_error?(data)
  err = AhlanApi.listing_error_message(data)
  retry_count = vars['retry_count'].to_i
  fallback_zids = Array(vars['fallback_zids']).map(&:to_s).reject(&:empty?)
  current_zid = vars['zone_zid'].to_s

  if retry_count < fallback_zids.length
    alt_zid = fallback_zids[retry_count]
    warn "[LISTINGS] store_list error zid=#{current_zid} msg=#{err} retry=#{retry_count + 1} alt_zid=#{alt_zid}"
    pages << {
      url: AhlanApi.store_list_url,
      page_type: 'listings',
      method: 'POST',
      headers: ReqHeaders::API_HEADERS,
      body: AhlanApi.store_list_body(alt_zid),
      priority: 85,
      vars: vars.merge(
        'zone_zid' => alt_zid,
        'retry_count' => retry_count + 1,
        'listing_retry_from_zid' => current_zid
      ),
    }
  else
    warn "[LISTINGS] store_list failed after retries zid=#{current_zid} zone=#{vars['zone_name']} msg=#{err}"
  end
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
