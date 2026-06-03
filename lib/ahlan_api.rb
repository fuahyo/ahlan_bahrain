# frozen_string_literal: true

require 'digest'
require 'json'
require 'uri'

module AhlanApi
  RESTAURANT_VENDOR_TYPE = 1
  COUNTRY_ISO = 'BH'
  CURRENCY = 'BHD'
  CRAWLED_SOURCE = 'APP'
  ORDERING_TYPE = 'pickup'
  DEFAULT_LANGUAGE = '1'
  DEFAULT_APP_VERSION = 'Android 25.0.0'
  DEFAULT_OS_VERSION = 'Android 11'

  module_function

  def parse_json(content)
    JSON.parse(content)
  rescue JSON::ParserError
    nil
  end

  def response_body(data)
    data.is_a?(Hash) ? data['response'] : nil
  end

  def listing_error?(data)
    return true if data.nil?
    return true if data['message'].to_s.strip.downcase.include?('server error')

    resp = response_body(data)
    return true if resp.nil?

    http_code = resp['httpCode']
    http_code && http_code.to_i != 200
  end

  def listing_error_message(data)
    return 'empty payload' if data.nil?

    msg = data['message'].to_s.strip
    return msg unless msg.empty?

    resp = response_body(data)
    resp&.dig('Message').to_s.strip
  end

  def form_body(params)
    URI.encode_www_form(params.map { |k, v| [k.to_s, v.to_s] })
  end

  def six_in_one_body
    form_body(
      language: DEFAULT_LANGUAGE,
      user_id: '',
      os_version: DEFAULT_OS_VERSION,
      app_version: DEFAULT_APP_VERSION
    )
  end

  def store_list_body(location_zid)
    form_body(
      language: DEFAULT_LANGUAGE,
      open_restaurant: '',
      ordering_type: ORDERING_TYPE,
      sortby: '',
      orderby: '',
      location: location_zid
    )
  end

  def store_info_body(outlet_id:, location_id:)
    form_body(
      language: DEFAULT_LANGUAGE,
      outlet_id: outlet_id,
      city: '0',
      location: '0',
      user_id: '',
      token: '',
      location_id: location_id,
      block_number: '',
      ordering_type: ORDERING_TYPE
    )
  end

  def six_in_one_url
    "#{URLs::API_BASE}/six_in_one_guest"
  end

  def store_list_url
    "#{URLs::API_BASE}/store_list_guest"
  end

  def store_info_url
    "#{URLs::API_BASE}/store_info_mob2_guest"
  end

  def restaurant_url(city_url_index: 'bahrain', zone_url_index: nil, url_index:)
    parts = [URLs::WEB_BASE, city_url_index, zone_url_index, url_index].compact
    parts.join('/')
  end

  def item_url(city_url_index: 'bahrain', zone_url_index: nil, outlet_url_index:, product_url:)
    base = restaurant_url(
      city_url_index: city_url_index,
      zone_url_index: zone_url_index,
      url_index: outlet_url_index
    )
    "#{base}/#{product_url}"
  end

  def lead_id(restaurant_name, restaurant_city, restaurant_address)
    Digest::MD5.hexdigest([restaurant_name, restaurant_city, restaurant_address].compact.join(','))
  end

  def price_to_f(value)
    return nil if value.nil?

    str = value.to_s.strip
    return nil if str.empty? || str.downcase.include?('price on selection')

    num = str.gsub(/[^\d.]/, '').to_f
    num.zero? ? nil : num
  end

  def item_promoted?(original_price, discount_price, category_name: nil)
    orig = price_to_f(original_price)
    disc = price_to_f(discount_price)
    return true if orig && disc && disc < orig
    return true if category_name.to_s.match?(/%\s*off|promo|offer/i)

    false
  end

  def cuisine_name_hash(cuisine_string)
    return nil if cuisine_string.nil? || cuisine_string.to_s.strip.empty?

    cuisine_string.to_s.split(',').map(&:strip).reject(&:empty?).each_with_index.each_with_object({}) do |(name, idx), hash|
      hash["cuisine#{idx + 1}"] = name
    end
  end

  def delivers?(delivery_pickup_support)
    case delivery_pickup_support.to_i
    when 1, 3
      true
    when 2
      false
    else
      nil
    end
  end

  def permanently_closed?(open_restaurant:, open_status: nil, from_closed_list: false)
    return true if from_closed_list
    return false if open_restaurant.to_i == 1 || open_status.to_i == 1

    nil
  end

  def restaurant_tags_from_icons(icons)
    tags = Array(icons).map { |icon| icon['name'] }.compact.map(&:strip).reject(&:empty?)
    tags.empty? ? nil : tags
  end

  def scrape_timestamp(page)
    Time.parse(page['fetched_at']).strftime('%Y%m%d %H:%M:%S')
  rescue StandardError
    Time.now.strftime('%Y%m%d %H:%M:%S')
  end
end
