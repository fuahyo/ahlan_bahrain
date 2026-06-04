# frozen_string_literal: true

require './lib/headers'
require './lib/ahlan_api'

vars = page['vars'] || {}
data = AhlanApi.parse_json(content)

if data.nil?
  warn "[DETAILS] JSON parse failed outlet_id=#{vars['outlet_id']}"
elsif AhlanApi.listing_error?(data)
  warn "[DETAILS] API error outlet_id=#{vars['outlet_id']} msg=#{AhlanApi.listing_error_message(data)}"
else
  resp = AhlanApi.response_body(data) || {}
  outlet = resp['outlet_detail']

  if !outlet.is_a?(Hash)
    warn "[DETAILS] missing outlet_detail outlet_id=#{vars['outlet_id']}"
  elsif outlet['vendor_type'].to_i != AhlanApi::RESTAURANT_VENDOR_TYPE
    warn "[DETAILS] skip non-restaurant vendor_type=#{outlet['vendor_type']} outlet_id=#{vars['outlet_id']}"
  else
    restaurant_name = outlet['outlet_name']&.strip
    restaurant_address = outlet['contact_address']&.strip
    restaurant_city = outlet['city_name']&.strip
    restaurant_area = outlet['location_name']&.strip || vars['zone_name']
    restaurant_lat = outlet['latitude']&.to_f
    restaurant_long = outlet['longitude']&.to_f
    restaurant_lat = nil if restaurant_lat.to_f.zero?
    restaurant_long = nil if restaurant_long.to_f.zero?

    restaurant_rating = outlet['average_rating'].to_s.strip
    restaurant_rating = restaurant_rating.empty? ? nil : restaurant_rating.to_f
    restaurant_rating = nil if restaurant_rating.to_f.zero?

    main_cuisine = outlet['cuisine_name']&.strip
    main_cuisine = main_cuisine&.split(',')&.first&.strip
    main_cuisine = vars['listing_cuisine']&.strip if main_cuisine.nil? || main_cuisine.empty?
    main_cuisine = nil if main_cuisine.nil? || main_cuisine.to_s.strip.empty?

    cuisine_name = AhlanApi.cuisine_name_hash(outlet['cuisine_name'])
    phone_number = outlet['contact_phone']&.strip
    phone_number = nil if phone_number&.empty?

    url_index = outlet['url_index'] || vars['listing_url_index']
    city_url_index = outlet['city_url_index'] || 'bahrain'
    zone_url_index = outlet['zone_url_index']
    restaurant_url = AhlanApi.restaurant_url(
      city_url_index: city_url_index,
      zone_url_index: zone_url_index,
      url_index: url_index
    )

    lead_id = AhlanApi.lead_id(restaurant_name, restaurant_city, restaurant_address)
    restaurant_delivers = AhlanApi.delivers?(outlet['delivery_pickup_support'])
    restaurant_delivers = vars['listing_delivers'] if restaurant_delivers.nil?

    restaurant_tags = AhlanApi.restaurant_tags_from_icons(vars['listing_icons'])
    minimum_order = AhlanApi.price_to_f(outlet['minimum_order_amount'])
    delivery_fee = AhlanApi.price_to_f(outlet['delivery_cost_fixed'])

    restaurant_delivery_zones = if vars['zone_name']
      [{
        delivery_zone: vars['zone_name'],
        minimum_order_value: minimum_order,
        delivery_fee: delivery_fee,
        currency: AhlanApi::CURRENCY,
      }]
    end

    is_permanently_closed = AhlanApi.permanently_closed?(
      open_restaurant: outlet['open_restaurant'] || vars['listing_open_restaurant'],
      open_status: outlet['open_status'],
      from_closed_list: vars['from_closed_list'] == true
    )

    description = outlet['deeplink_description']&.strip
    description = nil if description&.empty?

    free_field = {
      outlets_id: outlet['outlets_id'] || vars['outlet_id'],
      vendors_id: outlet['vendors_id'] || vars['vendors_id'],
      vendor_code: outlet['vendor_code'],
      zone_url_index: zone_url_index,
      city_url_index: city_url_index,
      delivery_pickup_support: outlet['delivery_pickup_support'],
      open_status: outlet['open_status'],
      description: description,
    }

    begin
      outputs << {
        _collection: 'locations',
        _id: lead_id,
        date: AhlanApi.scrape_timestamp(page),
        url: restaurant_url,
        free_field: free_field,
        lead_id: lead_id,
        restaurant_name: restaurant_name,
        restaurant_address: restaurant_address,
        restaurant_post_code: nil,
        restaurant_area: restaurant_area,
        restaurant_lat: restaurant_lat,
        restaurant_long: restaurant_long,
        restaurant_city: restaurant_city,
        restaurant_country: AhlanApi::COUNTRY_ISO,
        restaurant_delivers: restaurant_delivers,
        phone_number: phone_number,
        restaurant_rating: restaurant_rating,
        restaurant_position: vars['rank_in_listing']&.to_i,
        number_of_ratings: nil,
        main_cuisine: main_cuisine,
        cuisine_name: cuisine_name,
        opening_hours: nil,
        restaurant_tags: restaurant_tags,
        restaurant_delivery_zones: restaurant_delivery_zones,
        img_url: outlet['featured_image'] || outlet['logo_image'],
        input_lat: vars['listing_lat'],
        input_long: vars['listing_long'],
        is_permanently_closed: is_permanently_closed,
      }
    rescue StandardError => e
      warn "[DETAILS] output error outlet_id=#{vars['outlet_id']} #{e.class}: #{e.message}"
    end

    menu_vars = vars.merge(
      'loc_id' => lead_id,
      'restaurant_name' => restaurant_name,
      'restaurant_url' => restaurant_url,
      'cuisine' => main_cuisine,
      'city_url_index' => city_url_index,
      'zone_url_index' => zone_url_index,
      'url_index' => url_index
    )
    item_count = AhlanApi.emit_menu_items(
      page: page,
      outlet: outlet,
      vars: menu_vars,
      outputs: outputs,
      log_prefix: '[DETAILS]'
    )
    if item_count.zero?
      warn "[DETAILS] no menu items outlet_id=#{vars['outlet_id']} categories=#{Array(outlet['category_list']).length}"
    else
      warn "[DETAILS] menu items=#{item_count} outlet_id=#{vars['outlet_id']} loc_id=#{lead_id}"
    end
  end
end

save_outputs(outputs) if outputs.length > 99 rescue nil
save_pages(pages) if pages.length > 99 rescue nil
