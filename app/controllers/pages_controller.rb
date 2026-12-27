# Standalone informational pages.
class PagesController < ApplicationController
  def location
    seo_canonical { |options| location_url(**options) }
    @seo_description = t("location_page.description")
    @landmarks = Landmark::ALL
  end
end
