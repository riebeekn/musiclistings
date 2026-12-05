defmodule MusicListings.Repo.Migrations.FixHtmlEntitiesInVenueGoogleMapUrls do
  use Ecto.Migration

  # Nine venues' map URLs were copied from Google's embed snippet with apostrophes left as
  # `&#39;` (e.g. `!2sLee&#39;s%20Palace`). In a URL the `&` starts a new parameter and the `#`
  # a fragment, so Google receives a truncated `pb` and answers 400: the venue page map is
  # blank. Percent-encode the apostrophe instead.
  def up do
    execute """
      UPDATE venues SET google_map_url = replace(google_map_url, '&#39;', '%27')
      WHERE google_map_url LIKE '%&#39;%'
    """
  end

  # Not reversible in a meaningful way (a `%27` may have been there before), and restoring
  # broken URLs is never wanted.
  def down, do: :ok
end
