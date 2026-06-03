# frozen_string_literal: true

# Hero source configuration — Ahlan Bahrain (app API, zone bootstrap).
# Spec: scraper_script/datahen_scraper_config/spec/hero_spec_clarification.md

module Hero
  module Source
    PLATFORM = :app
    STARTER_PATTERN = :zone_bootstrap
    COUNTRY_ISO = 'BH'
    CURRENCY = 'BHD'
    RESTAURANT_VENDOR_TYPE = 1

    module_function

    def web?
      PLATFORM == :web
    end

    def app?
      PLATFORM == :app
    end

    def crawled_source
      app? ? 'APP' : 'WEB'
    end
  end
end
