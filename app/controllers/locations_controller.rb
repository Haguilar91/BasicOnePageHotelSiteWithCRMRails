# Where the hotel is and how to get there, on its own page so it can rank for
# "hotel en el centro de Querétaro" instead of living at the bottom of the
# homepage.
class LocationsController < ApplicationController
  def show
    seo_canonical { |options| location_url(**options) }
    @seo_full_title = helpers.page_content("location_meta_title", t("seo.location_title"))
    @seo_description = helpers.page_content("location_meta_description") ||
      t("seo.location_description", address: helpers.page_content("address_line", t("seo.location_address_fallback")))
    @rooms = Room.order(:position, :id)
  end
end
