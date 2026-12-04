defmodule MusicListings.Parsing.VenueParsers.BaseParsers.ElfsightParser do
  @moduledoc """
  Base parser for Elfsight Event Calendar widgets.

  Elfsight widgets come in two formats:

    * **Embedded** - the widget's boot response (the parser's `source_url`)
      carries the events in `settings.events`. Use `retrieve_events_fun/0`.
    * **Source** - newer widgets keep their events in a separate "source",
      and the boot response only has the source's id in `settings.source`
      and a `public_widget_token`. The events come from Elfsight's
      widget-data API, which needs that token: `query` lists the upcoming
      occurrences, and `items` returns the events they belong to. Use
      `retrieve_source_events_fun/1` and `source_events/1`, which yield one
      event per occurrence, so a recurring event is listed for each of its
      dates. Use `source_event_id/1` and `source_event_date/1` for those.
  """
  alias MusicListings.HttpClient
  alias MusicListings.HttpClient.Response
  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListingsUtilities.DateHelpers

  require Logger

  @widget_data_base "https://widget-data.service.elfsight.com/api/event-calendar/v1/sources"

  # How many upcoming occurrences to ask for. The widget asks for 31.
  @occurrence_limit 100

  def retrieve_events_fun do
    fn url -> HttpClient.get(url) end
  end

  @doc """
  Fetches the events of a source-format widget (see the moduledoc), given the
  widget's id. The returned body is JSON of the upcoming `"occurrences"` and
  the `"items"` they belong to, for `source_events/1`. A non-200 response from
  any of the requests is returned as is.
  """
  def retrieve_source_events_fun(widget_id) do
    fn boot_url ->
      with {:ok, %Response{status: 200, body: boot_body}} <- HttpClient.get(boot_url),
           {:ok, source_id, token} <- source_and_token(boot_body, widget_id),
           {:ok, occurrences} <- fetch_occurrences(source_id, token),
           {:ok, items} <- fetch_items(source_id, token, occurrences) do
        {:ok, Response.new(200, Jason.encode!(%{"occurrences" => occurrences, "items" => items}))}
      end
    end
  end

  defp source_and_token(boot_body, widget_id) do
    widget_data = ParseHelpers.maybe_decode!(boot_body)["data"]["widgets"][widget_id]["data"]

    case widget_data do
      %{"settings" => %{"source" => source_id}, "public_widget_token" => token}
      when is_binary(source_id) and is_binary(token) ->
        {:ok, source_id, token}

      _other ->
        {:error, "Elfsight widget #{widget_id} has no event source"}
    end
  end

  defp fetch_occurrences(source_id, token) do
    query =
      URI.encode_query(%{
        "timeZone" => "America/Toronto",
        "inLocalTimeZone" => "true",
        "selection[mode]" => "count",
        "selection[limit]" => @occurrence_limit,
        "selection[pastLimit]" => 0,
        "selection[groupBy]" => "none",
        "selection[repeatsAfterNow]" => 30
      })

    with {:ok, payload} <-
           get_widget_data("#{@widget_data_base}/#{source_id}/query?#{query}", token) do
      if payload["pageInfo"]["hasNextPage"] do
        Logger.warning(
          "Elfsight source #{source_id} has more than #{@occurrence_limit} upcoming occurrences"
        )
      end

      {:ok, payload["upcoming"]["none"] || []}
    end
  end

  defp fetch_items(_source_id, _token, []), do: {:ok, []}

  defp fetch_items(source_id, token, occurrences) do
    ids =
      occurrences
      |> Enum.map(& &1["eventId"])
      |> Enum.uniq()
      |> Enum.join(",")

    get_widget_data(
      "#{@widget_data_base}/#{source_id}/items?#{URI.encode_query(%{"ids" => ids})}",
      token
    )
  end

  defp get_widget_data(url, token) do
    case HttpClient.get(url, [{"x-widget-token", token}]) do
      {:ok, %Response{status: 200, body: body}} ->
        {:ok, ParseHelpers.maybe_decode!(body)["payload"]}

      other ->
        other
    end
  end

  @doc """
  The events of a source-format widget's body, one per occurrence: the event,
  with its `"start"` and `"end"` replaced by the occurrence's.
  """
  def source_events(body) do
    %{"occurrences" => occurrences, "items" => items} = ParseHelpers.maybe_decode!(body)
    items_by_id = Map.new(items, &{&1["id"], &1})

    occurrences
    |> Enum.filter(&Map.has_key?(items_by_id, &1["eventId"]))
    |> Enum.map(fn occurrence ->
      Map.merge(items_by_id[occurrence["eventId"]], Map.take(occurrence, ["start", "end"]))
    end)
  end

  @doc """
  The id of an event from `source_events/1`. Each occurrence of a recurring
  event shares the event's id, so they're told apart by date.
  """
  def source_event_id(%{"repeatPeriod" => "noRepeat"} = event), do: event["id"]
  def source_event_id(event), do: "#{event["id"]}_#{event["start"]["date"]}"

  @doc """
  The date of an event from `source_events/1`: its occurrence's date, which
  already accounts for any recurrence.
  """
  def source_event_date(event), do: start_date(event)

  def next_page_url(_body, _current_url) do
    # no next page
    nil
  end

  def event_id(event) do
    event["id"]
  end

  def ignored_event_id(event) do
    event["id"]
  end

  def event_title(event) do
    event["name"]
    |> String.trim()
  end

  def performers(event) do
    [event_title(event)]
    |> Performers.new()
  end

  def event_date(event) do
    candidate_date = start_date(event)

    cond do
      is_nil(candidate_date) ->
        nil

      weekly_recurring?(event) and not recurrence_ended?(event) ->
        next_weekly_occurrence(candidate_date)

      true ->
        candidate_date
    end
  end

  defp next_weekly_occurrence(start_date) do
    today = DateHelpers.today()

    if Date.compare(start_date, today) != :lt do
      # The series starts today or in the future - the first occurrence is the start date
      start_date
    else
      # Calculate how many days have passed since the initial date
      days_since_initial = Date.diff(today, start_date)

      # Determine the next upcoming occurrence (add days to reach the next week)
      days_until_next =
        case rem(days_since_initial, 7) do
          0 -> 0
          remainder -> 7 - remainder
        end

      # Calculate the next occurrence
      Date.add(today, days_until_next)
    end
  end

  defp start_date(event) do
    if is_map(event["start"]) do
      [year_string, month_string, day_string] = event["start"]["date"] |> String.split("-")

      {:ok, date} =
        ParseHelpers.build_date_from_year_month_day_strings(year_string, month_string, day_string)

      date
    else
      nil
    end
  end

  # Elfsight represents weekly recurrence two ways: the legacy "weeklyOn"
  # repeatPeriod, and the newer "custom" repeatPeriod with a weekly frequency.
  defp weekly_recurring?(event) do
    event["repeatPeriod"] == "weeklyOn" or
      (event["repeatPeriod"] == "custom" and event["repeatFrequency"] == "weekly" and
         event["repeatInterval"] in [nil, 1])
  end

  # A recurring series that ended in the past should not produce future
  # occurrences - falling through to the raw (past) start date lets the crawler
  # filter it out.
  defp recurrence_ended?(event) do
    with "onDate" <- event["repeatEnds"],
         %{"date" => date_string} when is_binary(date_string) <- event["repeatEndsDate"],
         [year_string, month_string, day_string] <- String.split(date_string, "-"),
         {:ok, end_date} <-
           ParseHelpers.build_date_from_year_month_day_strings(
             year_string,
             month_string,
             day_string
           ) do
      Date.compare(end_date, DateHelpers.today()) == :lt
    else
      _no_end_date -> false
    end
  end

  def additional_dates(_event) do
    []
  end

  def event_time(event) do
    if is_map(event["start"]) do
      case event["start"]["time"]
           |> without_seconds()
           |> ParseHelpers.build_time_from_time_string() do
        {:ok, time} -> time
        {:error, _reason} -> nil
      end
    else
      nil
    end
  end

  # Source-format events have "21:00:00", embedded ones "21:00"
  defp without_seconds(time) when is_binary(time) do
    time
    |> String.split(":")
    |> Enum.take(2)
    |> Enum.join(":")
  end

  defp without_seconds(time), do: time

  def price(_event) do
    Price.unknown()
  end

  def age_restriction(_event) do
    :unknown
  end

  def ticket_url(_event) do
    nil
  end

  def details_url(event) do
    event["buttonLink"]["rawValue"]
    |> case do
      "" -> nil
      details_url -> details_url
    end
  end
end
