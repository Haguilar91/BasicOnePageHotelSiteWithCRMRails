require "test_helper"

class LandingPagesTest < ActionDispatch::IntegrationTest
  setup do
    @room = create_es(Room, name: "Habitación doble 3 personas", price: "$1,000 MXN",
      features: "2 camas Matrimoniales\r\nWi-Fi")
  end

  # --- room types --------------------------------------------------------

  test "a room type page lists its rooms and nobody else's" do
    create_es(Room, name: "Habitación Sencilla")

    get room_type_path(slug: "doble")
    assert_response :success
    assert_select "h2", text: "Habitación doble 3 personas"
    assert_select "h2", text: "Habitación Sencilla", count: 0
    assert_select "[data-book-room=?]", "Habitación doble 3 personas"
    assert_match "$1,000 MXN", response.body
  end

  test "a type with no rooms has no page, no link and no sitemap entry" do
    get room_type_path(slug: "familiar")
    assert_response :not_found

    get root_path
    assert_select "a[href=?]", "/habitaciones/familiar", false

    get sitemap_path
    assert_no_match "habitaciones/familiar", response.body
  end

  test "each page has its own title, description, canonical and hreflang in both languages" do
    { "/habitaciones/doble" => "room_types.double", "/ubicacion" => "location_page" }.each do |path, scope|
      { es: path, en: "/en#{path}" }.each do |locale, url|
        get url
        assert_response :success
        assert_select "h1", 1
        assert_match I18n.t("#{scope}.title", locale:), css_select("title").text
        assert_equal I18n.t("#{scope}.description", locale:), css_select('meta[name="description"]').first["content"]
        assert_equal "http://www.example.com#{url}", css_select('link[rel="canonical"]').first["href"]
        assert_equal({ "es" => "http://www.example.com#{path}", "en" => "http://www.example.com/en#{path}",
                       "x-default" => "http://www.example.com#{path}" },
          css_select('link[rel="alternate"]').to_h { |link| [ link["hreflang"], link["href"] ] })
        css_select('script[type="application/ld+json"]').each { |script| JSON.parse(script.text) }
      end
    end
  end

  test "descriptions fit in a search result without being cut" do
    %i[es en].product(%w[room_types.single room_types.double room_types.family location_page]).each do |locale, scope|
      assert_operator I18n.t("#{scope}.description", locale:).length, :<=, 160, "#{locale} #{scope}"
    end
  end

  test "the new pages are in the sitemap in both languages" do
    get sitemap_path
    locs = Nokogiri::XML(response.body).css("url > loc").map(&:text)
    %w[/habitaciones/doble /en/habitaciones/doble /ubicacion /en/ubicacion].each do |path|
      assert_includes locs, "http://www.example.com#{path}"
    end
  end

  test "menu links lead back to the homepage's sections from an inner page" do
    get location_path
    assert_select "a[href=?]", "/#habitaciones"

    get root_path
    assert_select "a[href=?]", "#habitaciones"
  end

  test "the location page gives walking times to the main sights" do
    get location_path
    assert_select "h3", text: "Plaza de Armas"
    assert_select "h3", text: "Teatro de la República"
    assert_select "h3", text: "Acueducto de Querétaro"
    assert_match "13 min a pie (1 km)", response.body
    assert_match "7 min a pie (550 m)", response.body
  end

  # --- images ------------------------------------------------------------

  test "room photos are lazy, come in several sizes and say what they show" do
    2.times { @room.photos.attach(**image_upload) }

    get root_path
    image = css_select("img[data-room-gallery-open]").first
    assert_equal "lazy", image["loading"]
    assert_match(/480w.*800w.*1200w/, image["srcset"])
    assert_equal "Habitación doble 3 personas con 2 camas matrimoniales en hotel del centro histórico de Querétaro, foto 1 de 2",
      image["alt"]
  end

  test "only the first photo of a room page loads right away" do
    2.times { @room.photos.attach(**image_upload) }

    get room_type_path(slug: "doble")
    images = css_select("img[data-room-gallery-open]")
    assert_nil images.first["loading"]
    assert_equal "high", images.first["fetchpriority"]
    assert_equal "lazy", images.last["loading"]
  end

  # --- one phone number --------------------------------------------------

  test "structured data names one phone even when there are several lines" do
    PhoneNumber.create!(number: "+52 442 111 1111", whatsapp_active: true)
    PhoneNumber.create!(number: "+52 442 222 2222", call_active: true)
    PhoneNumber.create!(number: "+52 442 333 3333")

    get root_path
    # Guests still see every line in the contact section.
    [ "+52 442 111 1111", "+52 442 222 2222", "+52 442 333 3333" ].each do |number|
      assert_select "#contacto a[href^='tel:']", text: /#{Regexp.escape(number)}/
    end
    data = JSON.parse(css_select('script[type="application/ld+json"]').first.text)
    assert_equal "+524422222222", data["telephone"]
  end

  # --- analytics ---------------------------------------------------------

  test "nothing is measured without an ID, or away from the live site" do
    as_live_site { get root_path }
    assert_no_match "gtag/js", response.body

    with_measurement_id("G-TEST12345") { get root_path }
    assert_no_match "googletagmanager", response.body
  end

  test "the live site loads GA4 with the configured ID" do
    with_measurement_id("G-TEST12345") { as_live_site { get root_path } }
    assert_match "gtag/js?id=G-TEST12345", response.body
    assert_match "GTM-KB8ZG2DZ", response.body
    assert_select "script[src*=?]", "/analytics"
  end

  test "signed-in staff are not measured" do
    create_user(email: "staff@example.com")
    host! "hotel.example"
    post user_session_path, params: { user: { email: "staff@example.com", password: "password123" } }
    with_measurement_id("G-TEST12345") { as_live_site { get root_path } }
    assert_response :success
    assert_no_match "googletagmanager", response.body
  end

  test "a malformed ID is ignored rather than written into the page" do
    with_measurement_id("G-1');alert(1)//") { as_live_site { get root_path } }
    assert_no_match "gtag/js", response.body
  end

  private

  def with_measurement_id(id)
    ENV["GA_MEASUREMENT_ID"] = id
    yield
  ensure
    ENV.delete("GA_MEASUREMENT_ID")
  end

  def as_live_site
    original_env = Rails.env
    Rails.env = "production"
    ENV["SITE_HOST"] = "hotel.example"
    host! "hotel.example"
    yield
  ensure
    ENV.delete("SITE_HOST")
    Rails.env = original_env
    host! "www.example.com"
  end
end
