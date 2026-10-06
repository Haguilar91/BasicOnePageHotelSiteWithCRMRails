require "test_helper"

class SeoTest < ActionDispatch::IntegrationTest
  # --- canonical ---------------------------------------------------------
  #
  # The reason this file exists: several routes reach the same page, and left
  # undeclared a crawler treats them as separate pages competing with one
  # another. Each group below must collapse onto a single canonical URL.

  test "every route that renders the Spanish homepage points at one canonical URL" do
    %w[/ /es /home/index /es/home/index].each do |path|
      get path
      assert_response :success
      assert_equal "http://www.example.com/", canonical, "for #{path}"
    end
  end

  test "every route that renders the English homepage points at one canonical URL" do
    %w[/en /en/home/index].each do |path|
      get path
      assert_response :success
      assert_equal "http://www.example.com/en", canonical, "for #{path}"
    end
  end

  test "announcement pages are canonical to themselves, per locale" do
    announcement = create_announcement

    get announcement_path(id: announcement.id)
    assert_equal "http://www.example.com/announcements/#{announcement.id}", canonical

    get announcement_path(id: announcement.id, locale: :en)
    assert_equal "http://www.example.com/en/announcements/#{announcement.id}", canonical
  end

  # --- hreflang ----------------------------------------------------------

  test "each page lists every locale plus x-default, and does so reciprocally" do
    expected = {
      "es" => "http://www.example.com/",
      "en" => "http://www.example.com/en",
      "x-default" => "http://www.example.com/"
    }

    # Google requires the set to be identical on every language version,
    # including a self-reference — a one-way hreflang is ignored outright.
    %w[/ /en].each do |path|
      get path
      assert_equal expected, alternates, "for #{path}"
    end
  end

  test "hreflang follows the page, not just the homepage" do
    announcement = create_announcement
    get announcement_path(id: announcement.id)

    assert_equal "http://www.example.com/announcements/#{announcement.id}", alternates["es"]
    assert_equal "http://www.example.com/en/announcements/#{announcement.id}", alternates["en"]
  end

  # --- title and description ---------------------------------------------

  test "the homepage title leads with what people search for, per locale" do
    create_es(PageContent, key: "site_title", content: "Hotel Mesón del Bosque")

    get root_path
    assert_equal I18n.t("seo.home_title", locale: :es), title
    assert_equal title, meta_property("og:title")
    assert_equal title, meta_name("twitter:title")
    # The site name stays the plain name everywhere it names the site.
    assert_equal "Hotel Mesón del Bosque", meta_property("og:site_name")
    assert_equal "Hotel Mesón del Bosque", meta_name("application-name")

    get root_path(locale: :en)
    assert_equal I18n.t("seo.home_title", locale: :en), title
    assert_equal title, meta_property("og:title")
  end

  test "the homepage title can be overridden from the admin panel" do
    create_es(PageContent, key: "home_meta_title", content: "Mesón del Bosque, Querétaro")

    get root_path
    assert_equal "Mesón del Bosque, Querétaro", title
  end

  test "inner pages put their own name in front of the site name" do
    create_es(PageContent, key: "site_title", content: "Hotel Mesón del Bosque")
    get announcements_path

    assert_equal "Anuncios · Hotel Mesón del Bosque", title
  end

  test "a page's own description wins over the site default" do
    announcement = create_announcement(description: "20% de descuento en julio")
    get announcement_path(id: announcement.id)

    assert_equal "20% de descuento en julio", description
  end

  test "the homepage description is editable from the admin panel" do
    create_es(PageContent, key: "meta_description", content: "Hotel boutique en el centro de Querétaro.")

    get root_path
    assert_equal "Hotel boutique en el centro de Querétaro.", description
  end

  test "the description falls back to a translated default when nothing is set" do
    get root_path
    assert_equal I18n.t("seo.default_description", locale: :es), description

    get root_path(locale: :en)
    assert_equal I18n.t("seo.default_description", locale: :en), description
  end

  test "an over-long description is cut on a word boundary" do
    create_es(PageContent, key: "meta_description", content: "palabra " * 60)

    get root_path
    assert_operator description.length, :<=, 160
    assert description.end_with?("…"), description
    assert_not description.include?("palabr…"), "should not cut mid-word"
  end

  test "HTML in the admin's copy never leaks into the meta tags" do
    create_es(PageContent, key: "meta_description", content: "<b>Hotel</b> boutique")

    get root_path
    assert_equal "Hotel boutique", description
  end

  # --- link previews -----------------------------------------------------

  test "the page carries Open Graph and Twitter cards" do
    get root_path

    assert_equal "website", meta_property("og:type")
    assert_equal "http://www.example.com/", meta_property("og:url")
    assert_equal "es_MX", meta_property("og:locale")
    assert_equal "en_US", meta_property("og:locale:alternate")
    assert_equal "summary_large_image", meta_name("twitter:card")
  end

  test "the English page declares the English locale" do
    get root_path(locale: :en)

    assert_equal "en_US", meta_property("og:locale")
    assert_equal "es_MX", meta_property("og:locale:alternate")
    assert_select "html[lang=?]", "en"
  end

  # --- structured data ---------------------------------------------------

  test "the homepage carries valid Hotel structured data built from real records" do
    create_es(PageContent, key: "site_title", content: "Hotel Mesón del Bosque")
    create_es(PageContent, key: "address_line", content: "Allende Norte 82, Querétaro")
    create_es(PageContent, key: "contact_email", content: "hola@example.com")
    create_es(Feature, title: "Wi-Fi gratis")
    PhoneNumber.create!(number: "+52 442 212 3456", call_active: true)

    get root_path
    data = JSON.parse(json_ld)

    assert_equal "https://schema.org", data["@context"]
    assert_equal "Hotel", data["@type"]
    assert_equal "Hotel Mesón del Bosque", data["name"]
    assert_equal "http://www.example.com/", data["url"]
    assert_equal "+524422123456", data["telephone"], "should use the flagged call line"
    assert_equal "hola@example.com", data["email"]
    assert_equal "Allende Norte 82, Querétaro", data.dig("address", "streetAddress")
    assert_equal "PostalAddress", data.dig("address", "@type")
    assert_includes data["amenityFeature"].map { |f| f["name"] }, "Wi-Fi gratis"
  end

  test "structured data carries the hotel's facts, with prices taken from the rooms" do
    create_es(Room, name: "Sencilla", price: "$720")
    create_es(Room, name: "Doble", price: "Desde $1,200 / noche")

    get root_path
    data = JSON.parse(json_ld)

    assert_equal "MXN 720 – 1,200", data["priceRange"]
    assert_equal "76000", data.dig("address", "postalCode")
    assert_equal "15:00", data["checkinTime"]
    assert_equal "12:00", data["checkoutTime"]
    assert_equal true, data["petsAllowed"]
    # No coordinates entered yet, so no pin rather than a guessed one.
    assert_not data.key?("geo")
  end

  test "coordinates appear once both are entered" do
    create_es(PageContent, key: "geo_latitude", content: "20.5951")
    create_es(PageContent, key: "geo_longitude", content: "-100.3929")

    get root_path
    assert_equal({ "@type" => "GeoCoordinates", "latitude" => 20.5951, "longitude" => -100.3929 },
      JSON.parse(json_ld)["geo"])
  end

  # --- images ------------------------------------------------------------

  test "uploads get one permanent URL, the same in every locale" do
    global = PageContent.create!(key: "global")
    global.logo.attach(io: StringIO.new("png"), filename: "logo.png", content_type: "image/png")

    get root_path(locale: :en)
    image = meta_property("og:image")

    # Proxied rather than a redirect to a signed URL that expires, so
    # Cloudflare can cache it and chat apps can still fetch it later.
    assert_match %r{\Ahttp://www\.example\.com/rails/active_storage/blobs/proxy/}, image
    assert_no_match(/locale=/, response.body[/[^"]*active_storage[^"]*/])

    get root_path
    assert_equal image, meta_property("og:image")
  end

  test "structured data stays off the pages it does not describe" do
    get announcements_path
    assert_select 'script[type="application/ld+json"]', false
  end

  test "structured data omits contact fields that are not filled in" do
    get root_path
    data = JSON.parse(json_ld)

    # compact_blank must drop empty keys rather than emit nulls, which
    # Google's validator flags.
    assert_not data.key?("email")
    assert_not data.value?(nil)
  end

  # --- sitemap and robots ------------------------------------------------

  test "the sitemap lists every locale of every page as its own entry" do
    announcement = create_announcement

    get sitemap_path
    assert_response :success
    assert_equal "application/xml", response.media_type

    doc = Nokogiri::XML(response.body)
    locs = doc.css("url > loc").map(&:text)
    %W[/ /en /announcements /en/announcements
       /announcements/#{announcement.id} /en/announcements/#{announcement.id}].each do |path|
      assert_includes locs, "http://www.example.com#{path}"
    end
    assert_equal locs.uniq, locs, "no page should be listed twice"

    # Both language versions carry the same, complete set of alternates.
    %w[http://www.example.com/ http://www.example.com/en].each do |loc|
      entry = doc.css("url").find { |u| u.at_css("loc").text == loc }
      links = entry.xpath("./*[local-name()='link']").to_h { |l| [ l["hreflang"], l["href"] ] }
      assert_equal({ "es" => "http://www.example.com/", "en" => "http://www.example.com/en",
                     "x-default" => "http://www.example.com/" }, links, "for #{loc}")
    end
  end

  test "the sitemap leaves out announcements that are switched off" do
    hidden = create_announcement(active: false)

    get sitemap_path
    assert_not_includes response.body, "/announcements/#{hidden.id}<"
  end

  test "robots keeps non-production deployments out of the index entirely" do
    # A staging copy on a public URL would otherwise be indexed and compete
    # with the real site for its own content.
    get robots_path
    assert_response :success
    assert_equal "text/plain", response.media_type
    assert_match(/User-agent: \*\nDisallow: \/\n/, response.body)
    assert_no_match(/Sitemap:/, response.body)
  end

  test "robots opens the site up and points at the sitemap on the live site" do
    as_live_site do
      get robots_path

      assert_match(/Sitemap: https:\/\/hotel\.example\/sitemap\.xml/, response.body)
      assert_match(%r{Disallow: /avo}, response.body)
      assert_no_match(/^Disallow: \/$/, response.body)
    end
  end

  test "robots shuts out a copy of the site served on another host" do
    # The scenario this guards: a staging deploy restored from a production
    # database dump. Same config, same content, different host — and it must
    # not invite crawlers in, or it competes with the real site.
    as_live_site(host: "hotel.example", requested_host: "staging.hotel.example") do
      get robots_path
      assert_match(/User-agent: \*\nDisallow: \/\n/, response.body)
      assert_no_match(/Sitemap:/, response.body)
    end
  end

  test "robots treats the www variant as the same site" do
    as_live_site(host: "hotel.example", requested_host: "www.hotel.example") do
      get robots_path
      assert_match(/Sitemap:/, response.body)
    end
  end

  test "a pre-launch deploy can serve correct URLs and still stay unindexed" do
    # The site goes up on hotelmesondelbosque.hectoraguilar.dev before the
    # real domain is pointed at it. Setting SITE_HOST there keeps canonical
    # URLs and link previews self-consistent for the people reviewing it,
    # and ALLOW_INDEXING=false is what keeps it out of search meanwhile.
    ENV["ALLOW_INDEXING"] = "false"
    as_live_site(host: "hotelmesondelbosque.hectoraguilar.dev") do
      get root_path
      assert_equal "https://hotelmesondelbosque.hectoraguilar.dev/", canonical

      get robots_path
      assert_match(/User-agent: \*\nDisallow: \/\n/, response.body)
      assert_no_match(/Sitemap:/, response.body)
    end
  ensure
    ENV.delete("ALLOW_INDEXING")
  end

  test "removing the hold is all it takes to go live" do
    as_live_site(host: "hotelmesondelbosque.com.mx") do
      get robots_path
      assert_match(%r{Sitemap: https://hotelmesondelbosque\.com\.mx/sitemap\.xml}, response.body)
      assert_no_match(/^Disallow: \/$/, response.body)
    end
  end

  # --- deployed host -----------------------------------------------------

  test "the domain ships with a default, so production needs no configuration" do
    assert_equal "hotelmesondelbosque.com.mx", Rails.configuration.x.site_host
  end

  test "SITE_HOST overrides the request host in every canonical URL" do
    # Without this the site can be indexed under whatever Host header
    # arrives — an IP, a staging domain, or an attacker-supplied value.
    as_live_site do
      get root_path
      assert_equal "https://hotel.example/", canonical
      assert_equal "https://hotel.example/en", alternates["en"]
    end
  end

  private

  def create_announcement(**overrides)
    create_es(Announcement, **{
      title: "Temporada de verano", description: "20% de descuento",
      start_date: Date.current, end_date: Date.current + 30, active: true
    }.merge(overrides))
  end

  # Pretends to be the live site: production, and answering on the very host
  # the canonical URLs name. `host!` is what makes request.host match, which
  # is what SeoHelper#canonical_host? checks.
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

  def title = css_select("title").first.text
  def canonical = css_select('link[rel="canonical"]').first["href"]
  def description = css_select('meta[name="description"]').first["content"]
  def json_ld = css_select('script[type="application/ld+json"]').first.text
  def meta_property(name) = css_select("meta[property='#{name}']").first&.[]("content")
  def meta_name(name) = css_select("meta[name='#{name}']").first&.[]("content")

  def alternates
    css_select('link[rel="alternate"]').to_h { |link| [ link["hreflang"], link["href"] ] }
  end
end
