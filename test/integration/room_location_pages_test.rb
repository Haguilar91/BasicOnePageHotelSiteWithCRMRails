require "test_helper"

# The room and location pages: each must be a real page of its own, with its
# own title, description, canonical, hreflang and sitemap entry.
class RoomLocationPagesTest < ActionDispatch::IntegrationTest
  setup do
    create_es(PageContent, key: "site_title", content: "Hotel Mesón del Bosque")
    @room = create_es(Room, name: "Suite Colonial", price: "$1,200", description: "Vista al jardín",
                            features: "Wi-Fi\nTV")
    @room.photos.attach(**image_upload)
    @other = create_es(Room, name: "Doble Estándar")
  end

  test "a room has its own page with its own title and description" do
    get room_path(id: @room)
    assert_response :success

    assert_equal I18n.t("seo.room_title", room: "Suite Colonial", locale: :es), css_select("title").first.text
    assert_equal "Suite Colonial. Vista al jardín", css_select('meta[name="description"]').first["content"]
    assert_select "h1", text: "Suite Colonial"
    assert_select "li", text: /Wi-Fi/
  end

  test "a room's canonical and hreflang follow its slug, in each locale" do
    get room_path(id: @room)
    slug = "#{@room.id}-suite-colonial"
    assert_equal "http://www.example.com/rooms/#{slug}", css_select('link[rel="canonical"]').first["href"]

    alternates = css_select('link[rel="alternate"]').to_h { |l| [ l["hreflang"], l["href"] ] }
    assert_equal "http://www.example.com/rooms/#{slug}", alternates["es"]
    assert_equal "http://www.example.com/en/rooms/#{slug}", alternates["en"]
    assert_equal alternates["es"], alternates["x-default"]

    get room_path(id: @room, locale: :en)
    assert_equal "http://www.example.com/en/rooms/#{slug}", css_select('link[rel="canonical"]').first["href"]
    assert_equal I18n.t("seo.room_title", room: "Suite Colonial", locale: :en), css_select("title").first.text
  end

  test "any other spelling of a room's URL redirects permanently to the canonical one" do
    get "/rooms/#{@room.id}"
    assert_redirected_to "/rooms/#{@room.id}-suite-colonial"
    assert_response :moved_permanently

    get "/en/rooms/#{@room.id}-old-name"
    assert_redirected_to "/en/rooms/#{@room.id}-suite-colonial"
  end

  test "an unknown room is a 404" do
    get "/rooms/999999"
    assert_response :not_found
  end

  test "a room page carries HotelRoom structured data" do
    get room_path(id: @room)
    data = JSON.parse(css_select('script[type="application/ld+json"]').first.text)
    types = data["@graph"].map { |node| node["@type"] }

    assert_equal %w[HotelRoom BreadcrumbList], types
    assert_equal "Suite Colonial", data["@graph"].first["name"]
  end

  test "the location page has its own title, canonical and hotel data" do
    get location_path
    assert_response :success

    assert_equal I18n.t("seo.location_title", locale: :es), css_select("title").first.text
    assert_equal "http://www.example.com/location", css_select('link[rel="canonical"]').first["href"]
    assert_includes css_select('meta[name="description"]').first["content"], "Hotel Mesón del Bosque"
    assert_equal "Hotel", JSON.parse(css_select('script[type="application/ld+json"]').first.text)["@type"]

    get location_path(locale: :en)
    assert_equal "http://www.example.com/en/location", css_select('link[rel="canonical"]').first["href"]
  end

  test "the sitemap lists every room and the location in both languages" do
    get sitemap_path
    locs = Nokogiri::XML(response.body).css("url > loc").map(&:text)

    [ @room, @other ].each do |room|
      assert_includes locs, "http://www.example.com/rooms/#{room.to_param}"
      assert_includes locs, "http://www.example.com/en/rooms/#{room.to_param}"
    end
    assert_includes locs, "http://www.example.com/location"
    assert_includes locs, "http://www.example.com/en/location"
  end

  test "the homepage links to each room page and to the location page" do
    get root_path
    assert_select "a[href=?]", room_path(id: @room)
    assert_select "a[href=?]", location_path
  end

  test "room cards serve responsive, lazy images with descriptive alt text" do
    get root_path
    img = css_select("img[data-room-gallery-open]").first

    assert_includes img["srcset"], "480w"
    assert_equal "lazy", img["loading"]
    assert_includes img["alt"], "Suite Colonial"
    assert_includes img["alt"], "Hotel Mesón del Bosque"
  end

  test "every listed number is shown, and in the structured data, call line first" do
    PhoneNumber.create!(number: "+52 442 111 1111", call_active: true, visible: true)
    PhoneNumber.create!(number: "+52 442 222 2222", whatsapp_active: true, visible: true)
    PhoneNumber.create!(number: "+52 442 333 3333", visible: true)

    [ root_path, location_path ].each do |path|
      get path
      %w[+524421111111 +524422222222 +524423333333].each do |number|
        assert_select "a[href=?]", "tel:#{number}", { minimum: 1 }, "#{number} on #{path}"
      end

      data = JSON.parse(css_select('script[type="application/ld+json"]').first.text)
      assert_equal %w[+524421111111 +524422222222 +524423333333], data["telephone"]
    end
  end
end
