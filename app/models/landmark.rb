# The sights the location page gives walking times to. Names and descriptions
# are in the locale files under `landmarks`.
#
# `meters` is an estimate of the walk from Allende Norte 82: the straight line
# between OpenStreetMap coordinates, plus about 30% for the street grid. The
# aqueduct is measured to the Mirador de los Arcos, its near end.
Landmark = Data.define(:key, :meters, :query) do
  # 80 m/min, an ordinary walking pace.
  def minutes = (meters / 80.0).round

  def directions_url(origin)
    "https://www.google.com/maps/dir/?" + {
      api: 1, origin: "#{origin}, Querétaro", destination: query, travelmode: "walking"
    }.to_query
  end
end

Landmark::ALL = [
  Landmark.new(key: :teatro_republica, meters: 550, query: "Teatro de la República, Querétaro"),
  Landmark.new(key: :jardin_zenea, meters: 700, query: "Jardín Zenea, Querétaro"),
  Landmark.new(key: :plaza_armas, meters: 1000, query: "Plaza de Armas, Querétaro"),
  Landmark.new(key: :acueducto, meters: 2200, query: "Mirador de los Arcos, Querétaro")
].freeze
