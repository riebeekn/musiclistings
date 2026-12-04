defmodule MusicListings.Parsing.VenueParsers.BovineParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.HttpClient.Response
  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.BovineParser

  @event_id "36a3190f-caae-4ef6-95e5-13aced9aaa46"

  setup do
    body = %{
      "occurrences" => read_fixture("query.json")["payload"]["upcoming"]["none"],
      "items" => read_fixture("items.json")["payload"]
    }

    event = body |> BovineParser.events() |> Enum.find(&(&1["id"] == @event_id))

    %{body: body, event: event}
  end

  defp read_fixture(name) do
    "#{File.cwd!()}/test/data/bovine/#{name}"
    |> File.read!()
    |> Jason.decode!()
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert BovineParser.source_url() ==
               "https://core.service.elfsight.com/p/boot/?page=https%3A%2F%2Fwww.bovinesexclub.com%2F&w=235dbcca-3a0a-4622-a874-ce1dd5f36933"
    end
  end

  describe "retrieve_events_fun/0" do
    test "fetches the occurrences and events from the widget's source", %{body: body} do
      assert {:ok, %Response{status: 200, body: json}} =
               BovineParser.retrieve_events_fun().(BovineParser.source_url())

      assert body == Jason.decode!(json)
    end
  end

  describe "events/1" do
    test "returns an event per occurrence", %{body: body} do
      events = BovineParser.events(body)

      assert 7 = Enum.count(events)

      assert ~w(2026-12-03 2026-12-04 2026-12-10 2026-12-11 2026-12-12 2026-12-18 2026-12-19) ==
               Enum.map(events, & &1["start"]["date"])
    end

    test "lists a recurring event on each of its dates" do
      item = %{"id" => "recurring", "name" => "Weekly", "repeatPeriod" => "weeklyOn"}

      body = %{
        "items" => [item],
        "occurrences" => [
          %{"eventId" => "recurring", "start" => %{"date" => "2026-12-03", "time" => "21:00:00"}},
          %{"eventId" => "recurring", "start" => %{"date" => "2026-12-10", "time" => "21:00:00"}}
        ]
      }

      events = BovineParser.events(body)

      assert ["recurring_2026-12-03", "recurring_2026-12-10"] ==
               Enum.map(events, &BovineParser.event_id/1)

      assert [~D[2026-12-03], ~D[2026-12-10]] == Enum.map(events, &BovineParser.event_date/1)
    end
  end

  describe "next_page_url/2" do
    test "returns the next page url", %{body: body} do
      assert nil == BovineParser.next_page_url(body, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert @event_id == BovineParser.event_id(event)
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert @event_id == BovineParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "Holiday Charity Show: Mouthbreaker W/ Iodine + Nullifier + Break N Run" ==
               BovineParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner:
                 "Holiday Charity Show: Mouthbreaker W/ Iodine + Nullifier + Break N Run",
               openers: []
             } == BovineParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-10] == BovineParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns a list of additional dates", %{event: event} do
      assert [] == BovineParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[21:00:00] == BovineParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :unknown, hi: nil, lo: nil} == BovineParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == BovineParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert nil == BovineParser.ticket_url(event)
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://www.bovinesexclub.com/#calendar-235dbcca-3a0a-4622-a874-ce1dd5f36933-event-#{@event_id}" ==
               BovineParser.details_url(event)
    end
  end
end
