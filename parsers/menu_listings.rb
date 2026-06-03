# frozen_string_literal: true

require './lib/headers'
require './lib/ahlan_api'

vars = page['vars'] || {}
data = AhlanApi.parse_json(content)
queued = 0

if data.nil?
  warn "[MENU_LISTINGS] JSON parse failed loc_id=#{vars['loc_id']}"
elsif AhlanApi.listing_error?(data)
  warn "[MENU_LISTINGS] API error loc_id=#{vars['loc_id']} msg=#{AhlanApi.listing_error_message(data)}"
else
  resp = AhlanApi.response_body(data) || {}
  categories = Array(resp.dig('outlet_detail', 'category_list'))

  if categories.empty?
    pages << {
      url: page['url'],
      page_type: 'menu',
      method: 'POST',
      headers: ReqHeaders::API_HEADERS,
      body: page['body'],
      priority: 60,
      vars: vars.merge('category_name' => nil),
    }
    queued = 1
  else
    categories.each do |category|
      next unless category.is_a?(Hash)

      category_name = category['category_name']&.strip
      pages << {
        url: page['url'],
        page_type: 'menu',
        method: 'POST',
        headers: ReqHeaders::API_HEADERS,
        body: page['body'],
        priority: 60,
        vars: vars.merge(
          'category_name' => category_name,
          'category_id' => category['category_id'],
          'category_url_key' => category['url_key']
        ),
      }
      queued += 1
    end
  end
end

warn "[MENU_LISTINGS] loc_id=#{vars['loc_id']} queued=#{queued} menu page(s)"
save_pages(pages) if pages.length > 99 rescue nil
