defmodule MusicListings do
  @moduledoc """
  Main API for the application
  """
  alias MusicListings.Accounts.User
  alias MusicListings.Crawler
  alias MusicListings.Curation
  alias MusicListings.Events
  alias MusicListings.Events.EventSuggestion
  alias MusicListings.Events.PagedEvents
  alias MusicListings.FeatureFlags
  alias MusicListings.Venues
  alias MusicListings.Venues.VenueSummary
  alias MusicListingsSchema.CrawlSummary
  alias MusicListingsSchema.Event
  alias MusicListingsSchema.IgnoredEvent
  alias MusicListingsSchema.SubmittedEvent
  alias MusicListingsSchema.Venue
  alias MusicListingsServices.EventSubmissionService

  @spec data_last_updated_on :: String.t()
  defdelegate data_last_updated_on, to: Crawler

  @spec ignore_crawl_error(pos_integer()) :: IgnoredEvent
  defdelegate ignore_crawl_error(crawl_error_id), to: Crawler

  @spec crawl_all_venues(User | nil) ::
          {:ok, CrawlSummary.t()} | {:error, :not_allowed | Ecto.Changeset.t()}
  defdelegate crawl_all_venues(user), to: Crawler, as: :crawl_all

  @spec crawl_venue(User | nil, pos_integer()) ::
          {:ok, CrawlSummary.t()} | {:error, :not_allowed | Ecto.Changeset.t()}
  defdelegate crawl_venue(user, venue_id), to: Crawler

  @type list_events_opts ::
          {:page, pos_integer()}
          | {:page_size, pos_integer()}
          | {:venue_ids, list(pos_integer())}
          | {:order_by, list(atom())}
          | {:from_date, Date.t()}
          | {:sort_by, :title | :venue}
          | {:search, String.t() | nil}
  @spec list_events(list(list_events_opts)) :: PagedEvents.t()
  defdelegate list_events(opts \\ []), to: Events

  @spec search_event_titles(String.t() | nil, keyword()) :: [EventSuggestion.t()]
  defdelegate search_event_titles(search_term, opts \\ []), to: Events

  @spec list_upcoming_events() :: [Event.t()]
  defdelegate list_upcoming_events, to: Events

  @spec list_submitted_events(User, list(list_events_opts)) :: PagedEvents.t()
  defdelegate list_submitted_events(user, opts \\ []), to: Events

  @spec fetch_event(pos_integer()) :: {:ok, Event.t()} | {:error, :not_found}
  defdelegate fetch_event(event_id), to: Events

  @spec list_feature_flags(User | nil) ::
          {:ok, list(FeatureFlags.feature_flag())} | {:error, :not_allowed}
  defdelegate list_feature_flags(user), to: FeatureFlags

  @spec set_feature_flag(User | nil, atom(), boolean()) ::
          {:ok, boolean()} | {:error, :not_allowed}
  defdelegate set_feature_flag(user, flag_name, enabled?), to: FeatureFlags

  @spec submit_event(
          attrs :: %{
            title: String.t(),
            venue: String.t(),
            date: Date.t(),
            time: String.t(),
            price: String.t(),
            url: String.t()
          }
        ) :: {:ok, SubmittedEvent.t()} | {:error, Ecto.Changeset.t()}
  defdelegate submit_event(attrs), to: EventSubmissionService, as: :process_submitted_event

  @spec update_event(User | nil, pos_integer(), map()) ::
          {:ok, Event.t()} | {:error, Ecto.Changeset.t() | :not_allowed | :not_found}
  defdelegate update_event(user, event_id, attrs), to: Events

  @spec delete_event(User | nil, pos_integer()) :: {:ok, Event} | {:error, :not_allowed}
  defdelegate delete_event(user, event_id), to: Events

  @spec clear_venue_events(User | nil, pos_integer()) ::
          {:ok, non_neg_integer()} | {:error, :not_allowed}
  defdelegate clear_venue_events(user, venue_id), to: Events

  @spec event_flagged?(pos_integer()) :: boolean()
  defdelegate event_flagged?(event_id), to: Curation, as: :flagged?

  @spec dismiss_event_flags(User | nil, pos_integer()) ::
          {:ok, non_neg_integer()} | {:error, :not_allowed}
  defdelegate dismiss_event_flags(user, event_id), to: Curation, as: :dismiss_flags

  @spec delete_submitted_events(User, list()) ::
          {:ok, non_neg_integer()} | {:error, :not_allowed}
  defdelegate delete_submitted_events(user, submitted_event_ids), to: Events

  @spec approve_submitted_event(User, pos_integer()) ::
          {:ok, Event} | {:error, :not_allowed | :venue_not_found | :submitted_event_not_found}
  defdelegate approve_submitted_event(user, submitted_event_id), to: EventSubmissionService

  @spec update_submitted_event(User, pos_integer(), map()) ::
          {:ok, SubmittedEvent.t()}
          | {:error, Ecto.Changeset.t() | :not_allowed | :submitted_event_not_found}
  defdelegate update_submitted_event(user, submitted_event_id, attrs), to: Events

  @spec fetch_submitted_event(User, pos_integer()) ::
          {:ok, SubmittedEvent.t()} | {:error, :not_allowed | :submitted_event_not_found}
  defdelegate fetch_submitted_event(user, submitted_event_id), to: Events

  @type list_venue_opts ::
          {:restrict_to_pulled_venues?, boolean()}
          | {:only_with_upcoming_events?, boolean()}
  @spec list_venues(list(list_venue_opts)) :: list(VenueSummary)
  defdelegate list_venues(opts \\ []), to: Venues

  @spec get_venue!(pos_integer()) :: Venue.t()
  defdelegate get_venue!(venue_id), to: Venues

  @spec fetch_venue_by_name(String.t()) :: {:ok, Venue} | {:error, :venue_not_found}
  defdelegate fetch_venue_by_name(venue_name), to: Venues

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
  defdelegate create_venue(user, attrs), to: Venues

  @spec set_pull_events(User | nil, pos_integer() | String.t(), boolean()) ::
          {:ok, Venue.t()} | {:error, Ecto.Changeset.t() | :not_allowed | :venue_not_found}
  defdelegate set_pull_events(user, venue_id, pull_events?), to: Venues
end
