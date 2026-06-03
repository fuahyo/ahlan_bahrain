# frozen_string_literal: true

require 'digest'
require './lib/headers'
require './lib/ahlan_api'

vars = page['vars'] || {}
data = AhlanApi.parse_json(content)
item_count = 0

if data.nil?
  warn "[MENU] JSON parse failed loc_id=#{vars['loc_id']}"
elsif AhlanApi.listing_error?(data)
  warn "[MENU] API error loc_id=#{vars['loc_id']} msg=#{AhlanApi.listing_error_message(data)}"
else
  resp = AhlanApi.response_body(data) || {}
  outlet = resp['outlet_detail'] || {}
  categories = Array(outlet['category_list'])
  target_category = vars['category_name']

  city_url_index = vars['city_url_index'] || outlet['city_url_index'] || 'bahrain'
  zone_url_index = vars['zone_url_index'] || outlet['zone_url_index']
  url_index = vars['url_index'] || outlet['url_index']
  restaurant_url = vars['restaurant_url']
  lead_id = vars['loc_id']
  restaurant_name = vars['restaurant_name'] || outlet['outlet_name']
  cuisine = vars['cuisine'] || outlet['cuisine_name']&.split(',')&.first&.strip

  categories.each do |category|
    next unless category.is_a?(Hash)

    menu_category = category['category_name']&.strip
    next if target_category && menu_category != target_category

    Array(category['products']).each_with_index do |product, idx|
      next unless product.is_a?(Hash)

      item_name = product['product_name']&.strip
      next if item_name.nil? || item_name.empty?

      begin
        item_price = AhlanApi.price_to_f(product['discount_price'])
        original_price = AhlanApi.price_to_f(product['original_price'])
        item_price = original_price if item_price.nil?

        item_is_promoted = AhlanApi.item_promoted?(
          product['original_price'],
          product['discount_price'],
          category_name: menu_category
        )

        product_url = product['product_url']
        item_url = if product_url && !product_url.empty?
                     AhlanApi.item_url(
                       city_url_index: city_url_index,
                       zone_url_index: zone_url_index,
                       outlet_url_index: url_index,
                       product_url: product_url
                     )
                   else
                     restaurant_url
                   end

        sku = product['product_id']&.to_s
        item_id = Digest::MD5.hexdigest("#{lead_id}_#{sku || item_name}_#{idx}")

        outputs << {
          _collection: 'items',
          _id: item_id,
          date: AhlanApi.scrape_timestamp(page),
          url: item_url,
          crawled_source: AhlanApi::CRAWLED_SOURCE,
          free_field: nil,
          currency: AhlanApi::CURRENCY,
          lead_id: lead_id,
          restaurant_id: lead_id,
          restaurant_name: restaurant_name,
          restaurant_url: restaurant_url,
          cuisine: cuisine,
          item_id: item_id,
          item_name: item_name,
          item_description: product['description']&.strip,
          item_price: item_price,
          original_price: original_price,
          item_is_promoted: item_is_promoted,
          menu_category: menu_category,
          menu_item_image_url: product['product_image'],
          category_name: menu_category,
          img_url: product['product_image'],
          is_available: product['available'].to_s == '1',
          item_attributes: nil,
          barcode: nil,
          sku: sku,
        }
        item_count += 1
      rescue StandardError => e
        warn "[MENU] item error loc_id=#{lead_id} product=#{product['product_id']} #{e.class}: #{e.message}"
      end
    end
  end

  warn "[MENU] loc_id=#{lead_id} category=#{target_category || 'ALL'} items=#{item_count}"
end

save_outputs(outputs) if outputs.length > 99 rescue nil
