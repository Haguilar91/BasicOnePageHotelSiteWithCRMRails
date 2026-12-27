require "test_helper"

class AnalyticsTest < ActionDispatch::IntegrationTest
  GA_TAG = "googletagmanager.com/gtag/js?id=G-0G1X7KXV97"

  test "GA4 loads for visitors on the live domain" do
    as_live_site do
      get root_path
      assert_includes response.body, GA_TAG
      assert_includes response.body, "gtag('config', 'G-0G1X7KXV97')"
      assert_select "script[src*=analytics]"
    end
  end

  test "GA4 also loads on the room and location pages" do
    room = create_es(Room, name: "Suite")
    as_live_site do
      get room_path(id: room)
      assert_includes response.body, GA_TAG
      get location_path
      assert_includes response.body, GA_TAG
    end
  end

  test "GA4 stays off for signed-in staff" do
    create_admin
    as_live_site do
      post user_session_path, params: { user: { email: "admin@example.com", password: "password123" } }
      get root_path
      assert_response :success
      assert_not_includes response.body, GA_TAG
    end
  end

  test "GA4 stays off a copy of the site served on another host" do
    as_live_site(requested_host: "staging.example") do
      get root_path
      assert_not_includes response.body, GA_TAG
    end
  end

  test "GA4 stays off outside production" do
    get root_path
    assert_not_includes response.body, GA_TAG
  end

  test "the booking modal reports availability_submit and whatsapp_click" do
    js = Rails.root.join("app/assets/javascripts/booking_modal.js").read
    assert_includes js, "trackEvent('availability_submit'"
    assert_includes js, "trackEvent('whatsapp_click'"
    assert_includes Rails.root.join("app/assets/javascripts/analytics.js").read, "call_click"
  end

  private

  def as_live_site(host: "hotel.example", requested_host: host)
    original_env = Rails.env
    Rails.env = "production"
    ENV["SITE_HOST"] = host
    host! requested_host
    yield
  ensure
    ENV.delete("SITE_HOST")
    Rails.env = original_env
    host! "www.example.com"
  end
end
