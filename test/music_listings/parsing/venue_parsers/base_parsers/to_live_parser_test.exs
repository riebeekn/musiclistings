defmodule MusicListings.Parsing.VenueParsers.BaseParsers.ToLiveParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.VenueParsers.BaseParsers.ToLiveParser

  setup_all do
    index_file_path = Path.expand("#{File.cwd!()}/test/data/to_live/index.json")
    %{events: index_file_path |> File.read!() |> ToLiveParser.events()}
  end

  # An entry with the given schedule text, or none
  defp body(fields, schedule \\ nil) do
    %{
      "items" => [%{"fields" => Map.put(fields, "tabContainer", link("container"))}],
      "includes" => %{
        "Entry" => [
          linked_entry("container", %{"tabs" => [link("tab")]}),
          linked_entry("tab", %{"tabContents" => [link("about"), link("schedule")]}),
          linked_entry("about", %{"title" => "About Event", "mainDescription" => "Every Friday"}),
          linked_entry("schedule", %{
            "title" => "Event Dates & Times",
            "mainDescription" => schedule
          })
        ]
      }
    }
  end

  defp link(id), do: %{"sys" => %{"id" => id}}
  defp linked_entry(id, fields), do: %{"sys" => %{"id" => id}, "fields" => fields}

  defp showings(events) do
    Enum.map(events, &{ToLiveParser.event_date(&1), ToLiveParser.event_time(&1)})
  end

  defp showings_of(events, title) do
    events
    |> Enum.filter(&(ToLiveParser.event_title(&1) =~ title))
    |> showings()
  end

  defp ids_of(events, title) do
    events
    |> Enum.filter(&(ToLiveParser.event_title(&1) =~ title))
    |> Enum.map(&ToLiveParser.event_id(&1, "venue"))
  end

  describe "events/1 with a published schedule" do
    test "returns only the dates with a show, each with its own time", %{events: events} do
      assert [
               {~D[2027-06-04], ~T[20:00:00]},
               {~D[2027-06-06], ~T[15:00:00]},
               {~D[2027-06-08], ~T[19:30:00]},
               {~D[2027-06-09], ~T[19:30:00]}
             ] == showings_of(events, "Orpheus")
    end

    test "returns an event for each show on the same date", %{events: events} do
      assert [{~D[2027-05-29], ~T[13:00:00]}, {~D[2027-05-29], ~T[19:30:00]}] ==
               showings_of(events, "Wicked")

      # listed on a line each
      assert [
               {~D[2027-01-22], ~T[19:30:00]},
               {~D[2027-01-23], ~T[13:00:00]},
               {~D[2027-01-23], ~T[19:30:00]}
             ] == showings_of(events, "Two Towers")
    end

    test "returns dates the entry itself doesn't have", %{events: events} do
      assert [{~D[2027-02-11], ~T[19:30:00]}, {~D[2027-02-12], ~T[19:30:00]}] ==
               showings_of(events, "NieR")
    end

    test "falls back to the entry's run when a date in it can't be read", %{events: events} do
      # "Saturday, December, 2026: 8 pm"
      assert [
               {~D[2026-12-03], ~T[20:00:00]},
               {~D[2026-12-04], nil},
               {~D[2026-12-05], ~T[20:00:00]}
             ] == showings_of(events, "NOVA")
    end

    test "reads the assorted ways a line is written" do
      for {line, times} <- [
            {"Friday, March 7, 2025: 8 pm", [~T[20:00:00]]},
            {"Friday, March 7, 2025 – 8:00 pm", [~T[20:00:00]]},
            {"Friday, March 7th - 7:30pm", [~T[19:30:00]]},
            {"Friday March 7 - 11 am & 2 pm", [~T[11:00:00], ~T[14:00:00]]},
            {"Friday, March 7 - 7:30 to 9:30 pm EST", [~T[19:30:00]]},
            {"Friday, March 7: 8 pm (doors open at 7 pm)", [~T[20:00:00]]},
            {"Friday, March 7: 3 pm (Day) & 7 pm (Night)", [~T[15:00:00], ~T[19:00:00]]},
            {"__New show added!__ Friday, March 7 - 6 pm - __sold out__", [~T[18:00:00]]},
            {"Friday, March 7, 2025: 8 pm\\\n\\\nPre-concert chat at 6:45 pm.", [~T[20:00:00]]},
            # no time, so the entry's is used
            {"Friday, March 7", [~T[19:00:00]]}
          ] do
        events = %{"dateTime" => "2025-03-07T19:00-05:00"} |> body(line) |> ToLiveParser.events()
        assert Enum.map(times, &{~D[2025-03-07], &1}) == showings(events), line
      end
    end

    test "works out the year of a run into the new year when it's left off" do
      events =
        %{"dateTime" => "2026-12-31T20:00-05:00", "eventEndDateTime" => "2027-01-02T20:00-05:00"}
        |> body("Thursday, December 31 - 8 pm\\\nSaturday, January 2 - 2 pm")
        |> ToLiveParser.events()

      assert [{~D[2026-12-31], ~T[20:00:00]}, {~D[2027-01-02], ~T[14:00:00]}] == showings(events)
    end

    test "ignores a schedule without the entry's own date" do
      events =
        %{"dateTime" => "2027-03-07T20:00-05:00"}
        |> body("Friday, March 7, 2025: 7 pm")
        |> ToLiveParser.events()

      assert [{~D[2027-03-07], ~T[20:00:00]}] == showings(events)
    end
  end

  describe "events/1 without a schedule" do
    test "reads the time as written, whether or not its offset is right for the date" do
      for {date_time, showing} <- [
            {"2027-02-14T15:00-04:00", {~D[2027-02-14], ~T[15:00:00]}},
            {"2027-02-14T15:00-05:00", {~D[2027-02-14], ~T[15:00:00]}},
            {"2027-07-01T23:30-05:00", {~D[2027-07-01], ~T[23:30:00]}},
            # the feed's placeholder
            {"2026-10-01T00:00-04:00", {~D[2026-10-01], nil}}
          ] do
        assert [showing] ==
                 %{"dateTime" => date_time} |> body() |> ToLiveParser.events() |> showings()
      end
    end

    test "only has a time for the first and last dates of a run" do
      events =
        %{"dateTime" => "2027-06-04T19:00-05:00", "eventEndDateTime" => "2027-06-06T14:00-05:00"}
        |> body()
        |> ToLiveParser.events()

      assert [
               {~D[2027-06-04], ~T[19:00:00]},
               {~D[2027-06-05], nil},
               {~D[2027-06-06], ~T[14:00:00]}
             ] == showings(events)
    end

    test "only returns the weekly day of a weekly series" do
      events =
        %{
          "dateTime" => "2026-10-01T12:00-04:00",
          "eventEndDateTime" => "2026-12-17T13:00-04:00",
          "tileDescription" => "A free weekly concert series every Thursday at noon."
        }
        |> body()
        |> ToLiveParser.events()

      assert 12 == Enum.count(events)

      for {date, time} <- showings(events) do
        assert 4 == Date.day_of_week(date)
        assert ~T[12:00:00] == time
      end
    end

    test "ignores an end before the start" do
      events =
        %{"dateTime" => "2027-02-14T15:00-05:00", "eventEndDateTime" => "2026-02-15T15:00-05:00"}
        |> body()
        |> ToLiveParser.events()

      assert [{~D[2027-02-14], ~T[15:00:00]}] == showings(events)
    end
  end

  describe "event_id/2" do
    test "still applies the feed's offset, to match the events already stored" do
      [event] = %{"dateTime" => "2027-02-14T15:00-04:00"} |> body() |> ToLiveParser.events()

      assert "venue_2027_02_14_14_00_00" == ToLiveParser.event_id(event, "venue")
    end

    test "adds the date for a run, and the time for a later show that day", %{events: events} do
      assert [
               "venue_2027_01_22_19_30_00_2027-01-22",
               "venue_2027_01_22_19_30_00_2027-01-23",
               "venue_2027_01_22_19_30_00_2027-01-23_19_30"
             ] == ids_of(events, "Two Towers")
    end

    test "is unchanged for the entry's own date when its schedule adds another", %{events: events} do
      assert ["venue_2027_02_12_18_30_00_2027-02-11", "venue_2027_02_12_18_30_00"] ==
               ids_of(events, "NieR")
    end

    test "is unique", %{events: events} do
      ids = ids_of(events, "")
      assert ids == Enum.uniq(ids)
    end
  end
end
