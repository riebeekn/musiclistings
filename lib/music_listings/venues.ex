defmodule MusicListings.Venues do
  @moduledoc """
  Context module for venue related functionality
  """
  import Ecto.Query

  alias Ecto.Changeset
  alias MusicListings.Accounts.User
  alias MusicListings.Repo
  alias MusicListings.Venues.VenueSummary
  alias MusicListingsSchema.Event
  alias MusicListingsSchema.Venue
  alias MusicListingsUtilities.DateHelpers

  @spec list_venues :: list(VenueSummary)
  def list_venues(opts \\ []) do
    restrict_to_pulled_venues? = Keyword.get(opts, :restrict_to_pulled_venues?, true)
    only_with_upcoming_events? = Keyword.get(opts, :only_with_upcoming_events?, false)
    today = DateHelpers.now() |> DateHelpers.to_eastern_date()

    Venue
    |> join(:left, [venue], event in Event,
      on: event.venue_id == venue.id and event.date >= ^today and is_nil(event.deleted_at)
    )
    |> maybe_restrict_to_pulled_venues(restrict_to_pulled_venues?)
    |> maybe_restrict_to_venues_with_upcoming_events(only_with_upcoming_events?)
    |> group_by([venue], [venue.id, venue.name, venue.street])
    |> order_by([venue], venue.name)
    |> select([venue, event], %{
      id: venue.id,
      name: venue.name,
      street: venue.street,
      pull_events?: venue.pull_events?,
      event_count: count(event.id)
    })
    |> Repo.all()
    |> Enum.map(&VenueSummary.new/1)
  end

  defp maybe_restrict_to_pulled_venues(query, false), do: query

  defp maybe_restrict_to_pulled_venues(query, true) do
    query
    |> where([venue], venue.pull_events?)
  end

  defp maybe_restrict_to_venues_with_upcoming_events(query, false), do: query

  defp maybe_restrict_to_venues_with_upcoming_events(query, true) do
    query
    |> having([_venue, event], count(event.id) > 0)
  end

  @spec get_venue!(pos_integer()) :: Venue.t()
  def get_venue!(venue_id), do: Repo.get!(Venue, venue_id)

  @spec fetch_venue_by_name(String.t()) :: {:ok, Venue} | {:error, :venue_not_found}
  def fetch_venue_by_name(venue_name) do
    from(venue in Venue, where: fragment("lower(?) = lower(?)", venue.name, ^venue_name))
    |> Repo.one()
    |> case do
      nil -> {:error, :venue_not_found}
      venue -> {:ok, venue}
    end
  end

  @spec fetch_venue_by_parser_module_name(String.t()) ::
          {:ok, Venue.t()} | {:error, :venue_not_found}
  def fetch_venue_by_parser_module_name(parser_module_name) do
    from(venue in Venue,
      where: fragment("lower(?) = lower(?)", venue.parser_module_name, ^parser_module_name)
    )
    |> Repo.one()
    |> case do
      nil -> {:error, :venue_not_found}
      venue -> {:ok, venue}
    end
  end

  @create_attrs [
    :name,
    :street,
    :city,
    :province,
    :country,
    :postal_code,
    :website,
    :google_map_url,
    :parser_module_name,
    :pull_events?
  ]
  @spec create_venue(
          User,
          attrs :: %{
            name: String.t(),
            street: String.t(),
            city: String.t(),
            province: String.t(),
            country: String.t(),
            postal_code: String.t(),
            website: String.t(),
            google_map_url: String.t(),
            parser_module_name: String.t(),
            pull_events?: boolean()
          }
        ) :: {:ok, Venue} | {:error, Ecto.Changeset.t() | :not_allowed}
  def create_venue(%User{role: :admin}, attrs) do
    %Venue{}
    |> Changeset.cast(attrs, @create_attrs)
    |> Changeset.validate_required(@create_attrs)
    |> validate_google_map_url()
    |> Repo.insert()
  end

  def create_venue(_user, _attrs) do
    {:error, :not_allowed}
  end

  # The venue page puts the URL straight into an <iframe> src. Copying it out of Google's
  # "Embed a map" snippet brings HTML entities along (`Lee&#39;s` for `Lee's`): in a URL the
  # `&` starts a new parameter and the `#` a fragment, which truncates `pb` and Google answers
  # 400. Percent-encode such characters instead (`%27` for an apostrophe).
  @google_map_embed_prefix "https://www.google.com/maps/embed?pb="
  @html_entity ~r/&(#\d+|#x[0-9a-f]+|[a-z]+);/i
  defp validate_google_map_url(changeset) do
    Changeset.validate_change(changeset, :google_map_url, fn :google_map_url, url ->
      cond do
        not String.starts_with?(url, @google_map_embed_prefix) ->
          [google_map_url: "must be a Google Maps embed URL (#{@google_map_embed_prefix}...)"]

        Regex.match?(@html_entity, url) ->
          [google_map_url: "contains an HTML entity such as &#39;; percent-encode it (e.g. %27)"]

        true ->
          []
      end
    end)
  end

  @doc """
  Turns crawling a venue on or off.  Admin only.
  """
  @spec set_pull_events(User | nil, pos_integer() | String.t(), boolean()) ::
          {:ok, Venue.t()} | {:error, Ecto.Changeset.t() | :not_allowed | :venue_not_found}
  def set_pull_events(%User{role: :admin}, venue_id, pull_events?)
      when is_boolean(pull_events?) do
    case Repo.get(Venue, venue_id) do
      nil ->
        {:error, :venue_not_found}

      venue ->
        venue
        |> Changeset.change(pull_events?: pull_events?)
        |> Repo.update()
    end
  end

  def set_pull_events(_user, _venue_id, _pull_events?), do: {:error, :not_allowed}
end
