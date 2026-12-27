defmodule MusicListings.Parsing.VenueParsers.BaseParsers.ToLiveParser do
  @moduledoc """
  Parser for extracing events from https://www.tolive.com

  The site is a JavaScript app that gets its content from Contentful's API, which this
  parser reads too.  An entry's own `dateTime` and `eventEndDateTime` are only the start
  and end of its run and are often wrong, so the showings come from the schedule that the
  details page shows, a text block titled e.g. "Event Dates & Times":

      Friday, June 4, 2027: 8 pm\\
      Saturday, June 5, 2027: 1 pm & 7:30 pm

  It's three links away from the entry (tab container, tab, text block), hence the
  `include=3` in the venues' source urls.

  `events/1` returns an event per showing: the entry, plus the showing's date, time and
  id suffix.  An entry whose schedule is missing or can't be read falls back to its
  `dateTime` and `eventEndDateTime`.  Those are typed in as Toronto time, but often with
  the wrong UTC offset for the date, so they're read as written, ignoring the offset.
  """
  alias MusicListings.HttpClient
  alias MusicListings.Parsing.ParseHelpers
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListingsUtilities.DateHelpers

  @schedule_title ~r/\b(date|time)s?\b/i
  @weekday ~r/\b(?:mon|tues|wednes|thurs|fri|satur|sun)day\b/i
  # i.e. "Friday, June 4, 2027: 8 pm", or "Friday, March 7th - 8 pm" in older entries
  @schedule_line ~r/\b(?:mon|tues|wednes|thurs|fri|satur|sun)day,?\s+(?<month>[a-z]+)\s+(?<day>\d{1,2})(?:st|nd|rd|th)?\b(?:,?\s+(?<year>\d{4}))?(?<times>.*)$/i
  # i.e. "8 pm", or "7:30 to 9:30 pm"
  @time ~r/(?<time>\d{1,2}(?::\d{2})?)\s*(?<meridiem>[ap]m)?(?:\s*(?:to|-|–)\s*\d{1,2}(?::\d{2})?\s*(?<end_meridiem>[ap]m))?/iu

  # How far before an entry's `dateTime` a schedule line without a year can be
  @days_before_opening 30

  @weekly_day ~r/\bevery\s+(monday|tuesday|wednesday|thursday|friday|saturday|sunday)\b/i
  @weekdays ~w(monday tuesday wednesday thursday friday saturday sunday)

  def retrieve_events_fun do
    fn url ->
      headers = [
        {"accept", "application/json, text/plain, */*"},
        {"authorization", "Bearer 6-Q_VzBlEPeEgD0gyS_c9s7a6N_0597J7RukeSb2hfA"}
      ]

      HttpClient.get(url, headers)
    end
  end

  def events(body) do
    body = ParseHelpers.maybe_decode!(body)
    linked_entries = Map.new(body["includes"]["Entry"] || [], &{&1["sys"]["id"], &1["fields"]})

    body["items"]
    |> Enum.reject(
      &(&1["fields"]["eventStatus"] == "Cancelled" || &1["fields"]["label1"] == "Cancelled" ||
          &1["fields"]["label1"] == "Postponed" || is_nil(&1["fields"]["dateTime"]))
    )
    |> Enum.flat_map(&split_showings(&1, linked_entries))
  end

  def next_page_url(_body, _current_url) do
    nil
  end

  # Built from the entry's `dateTime` converted using its offset, wrong or not, as it
  # was when that was also the event's date and time, so stored events keep matching.
  def event_id(event, venue_name) do
    date_string = ParseHelpers.add_seconds_to_datetime_string(event["fields"]["dateTime"])
    {:ok, datetime, _offset} = DateTime.from_iso8601(date_string)

    entry_id =
      ParseHelpers.build_id_from_venue_and_datetime(
        venue_name,
        DateHelpers.to_eastern_date(datetime),
        DateHelpers.to_eastern_time(datetime)
      )

    entry_id <> event["showing"].id_suffix
  end

  def event_title(event) do
    event["fields"]["billingName"]
  end

  def performers(event) do
    [event_title(event)]
    |> Performers.new()
  end

  def event_date(event), do: event["showing"].date

  # Each date is an event of its own, see `events/1`
  def additional_dates(_event), do: []

  def event_time(event), do: event["showing"].time

  def price(_event) do
    Price.unknown()
  end

  def age_restriction(_event) do
    :unknown
  end

  def ticket_url(event) do
    event["fields"]["ctaLabelUrl1"]
    |> case do
      nil -> nil
      ticket_url -> String.replace(ticket_url, "External:", "")
    end
  end

  def details_url(event) do
    slug = event["fields"]["id"] |> String.replace(" ", "-")
    "https://tolive.com/Event-Details-Page/reference/#{slug}"
  end

  # ===========================================================================
  # Showings
  # ===========================================================================
  defp split_showings(entry, linked_entries) do
    fields = entry["fields"]

    showings = scheduled_showings(fields, linked_entries) || run_showings(fields)

    showings
    |> Enum.chunk_by(fn {date, _time} -> date end)
    |> Enum.flat_map(&with_id_suffixes(&1, fields))
    |> Enum.map(&Map.put(entry, "showing", &1))
  end

  # The suffixes match how ids were built before the showings were split up: none for an
  # entry with a single date, otherwise the date.  Only a second showing on a date also
  # needs its time.
  defp with_id_suffixes([{date, _time} | _rest] = same_day_showings, fields) do
    date_suffix =
      if date == local_date(fields["dateTime"]) and not run?(fields), do: "", else: "_#{date}"

    same_day_showings
    |> Enum.with_index()
    |> Enum.map(fn
      {{date, time}, 0} ->
        %{date: date, time: time, id_suffix: date_suffix}

      {{date, time}, _later_showing} ->
        %{date: date, time: time, id_suffix: "_#{date}_#{Calendar.strftime(time, "%H_%M")}"}
    end)
  end

  # ===========================================================================
  # Showings from the schedule
  # ===========================================================================

  # A schedule is only used when all of its dates could be read and the entry's own date
  # is one of them.  Otherwise it has a typo, or is left over from the entry it was
  # copied from.
  defp scheduled_showings(fields, linked_entries) do
    opening_date = local_date(fields["dateTime"])

    showings =
      fields
      |> schedule_lines(linked_entries)
      |> Enum.flat_map(&line_showings(&1, fields))

    if :error not in showings and List.keymember?(showings, opening_date, 0) do
      showings
      |> Enum.uniq()
      |> Enum.sort_by(&sort_key/1)
    end
  end

  # nil times sort first
  defp sort_key({date, time}), do: {Date.to_iso8601(date), time && Time.to_iso8601(time)}

  defp schedule_lines(fields, linked_entries) do
    fields["tabContainer"]
    |> linked_entry(linked_entries)
    |> Map.get("tabs", [])
    |> Enum.flat_map(&(&1 |> linked_entry(linked_entries) |> Map.get("tabContents", [])))
    |> Enum.map(&linked_entry(&1, linked_entries))
    |> Enum.filter(&((&1["title"] || "") =~ @schedule_title))
    |> Enum.flat_map(&String.split(&1["mainDescription"] || "", "\n"))
    |> Enum.filter(&(&1 =~ @weekday))
  end

  defp linked_entry(link, linked_entries), do: linked_entries[link["sys"]["id"]] || %{}

  defp line_showings(line, fields) do
    with %{"times" => times} = captures <- Regex.named_captures(@schedule_line, line),
         {:ok, date} <- line_date(captures, fields) do
      times
      |> showing_times()
      |> case do
        [] -> [{date, opening_time_on(date, fields)}]
        times -> Enum.map(times, &{date, &1})
      end
    else
      _unreadable -> [:error]
    end
  end

  defp line_date(%{"year" => "", "month" => month, "day" => day}, fields) do
    earliest_date = fields["dateTime"] |> local_date() |> Date.add(-@days_before_opening)
    ParseHelpers.build_date_from_month_day_strings_anchored(month, day, earliest_date)
  end

  defp line_date(%{"year" => year, "month" => month, "day" => day}, _fields) do
    ParseHelpers.build_date_from_year_month_day_strings(year, month, day)
  end

  # i.e. ": 1 pm (relaxed performance) & 7:30 pm".  Only the first time either side of
  # the "&" is a showing, any other is a detail such as when doors open.
  defp showing_times(times) do
    times
    |> String.split(~r/&|\band\b/i)
    |> Enum.map(&showing_time/1)
    |> Enum.reject(&is_nil/1)
  end

  defp showing_time(string) do
    case Regex.named_captures(@time, string) do
      %{"meridiem" => "", "end_meridiem" => ""} -> nil
      %{"time" => time, "meridiem" => "", "end_meridiem" => meridiem} -> to_time(time, meridiem)
      %{"time" => time, "meridiem" => meridiem} -> to_time(time, meridiem)
      nil -> nil
    end
  end

  defp to_time(time, meridiem), do: ParseHelpers.time_from_time_string("#{time} #{meridiem}")

  defp opening_time_on(date, fields) do
    if date == local_date(fields["dateTime"]), do: start_time(fields["dateTime"])
  end

  # ===========================================================================
  # Showings from the start and end of the run, without a usable schedule
  # ===========================================================================

  # It's taken to be on every day of its run, unless its description says it's weekly,
  # e.g. "A free weekly concert series every Thursday at noon".
  defp run_showings(fields) do
    opening_date = local_date(fields["dateTime"])
    opening = {opening_date, start_time(fields["dateTime"])}

    if run?(fields) do
      [_opening_date | remaining_dates] =
        opening_date
        |> Date.range(local_date(fields["eventEndDateTime"]))
        |> Enum.to_list()

      [opening | remaining_showings(remaining_dates, opening, fields)]
    else
      [opening]
    end
  end

  # The end of a run is when its last show starts, e.g. a Sunday matinee closing a run
  # that opened on Saturday night.  There are no times for the dates in between.  A
  # weekly series is at the same time each week.
  defp remaining_showings(dates, {_opening_date, opening_time}, fields) do
    case Regex.run(@weekly_day, fields["tileDescription"] || "", capture: :all_but_first) do
      [weekday] ->
        day_of_week = Enum.find_index(@weekdays, &(&1 == String.downcase(weekday))) + 1
        for date <- dates, Date.day_of_week(date) == day_of_week, do: {date, opening_time}

      nil ->
        closing_date = local_date(fields["eventEndDateTime"])
        closing_time = start_time(fields["eventEndDateTime"])
        Enum.map(dates, &{&1, if(&1 == closing_date, do: closing_time)})
    end
  end

  # Guards against an invalid range too (e.g., API data has wrong year)
  defp run?(%{"dateTime" => start_string, "eventEndDateTime" => end_string})
       when is_binary(end_string) do
    end_string
    |> local_date()
    |> Date.after?(local_date(start_string))
  end

  defp run?(_fields), do: false

  # Midnight is what the feed has when no time was entered
  defp start_time(datetime_string) do
    case datetime_string |> local_datetime() |> NaiveDateTime.to_time() do
      ~T[00:00:00] -> nil
      time -> time
    end
  end

  defp local_date(datetime_string) do
    datetime_string
    |> local_datetime()
    |> NaiveDateTime.to_date()
  end

  # NaiveDateTime drops the offset without applying it
  defp local_datetime(datetime_string) do
    datetime_string
    |> ParseHelpers.add_seconds_to_datetime_string()
    |> NaiveDateTime.from_iso8601!()
  end
end
