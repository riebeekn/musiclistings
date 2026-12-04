defmodule MusicListings.Parsing.VenueParsers.ElMocamboParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.Performers
  alias MusicListings.Parsing.Price
  alias MusicListings.Parsing.VenueParsers.ElMocamboParser

  setup do
    index_json =
      "#{File.cwd!()}/test/data/el_mocambo/index.json"
      |> Path.expand()
      |> File.read!()

    events = ElMocamboParser.events(index_json)

    event = Enum.find(events, &(&1["id"] == 10_752))

    %{index_json: index_json, events: events, event: event}
  end

  describe "source_url/0" do
    test "returns expected value" do
      assert "https://elmocambo.com/wp-json/tribe/events/v1/events?per_page=50" ==
               ElMocamboParser.source_url()
    end
  end

  describe "events/1" do
    test "returns expected events", %{events: events} do
      assert 17 == Enum.count(events)
    end
  end

  describe "next_page_url/2" do
    test "returns nil on the last page", %{index_json: index_json} do
      assert nil == ElMocamboParser.next_page_url(index_json, nil)
    end
  end

  describe "event_id/1" do
    test "returns event id", %{event: event} do
      assert "el_mocambo_10752" == ElMocamboParser.event_id(event)
    end

    # 2027-02-06 19:00 has a show in each room
    test "gives shows at the same time their own ids", %{events: events} do
      ids = Enum.map(events, &ElMocamboParser.event_id/1)

      assert Enum.count(events) == ids |> Enum.uniq() |> Enum.count()
    end
  end

  describe "ignored_event_id/1" do
    test "returns ignored event id", %{event: event} do
      assert "el_mocambo_10752" == ElMocamboParser.ignored_event_id(event)
    end
  end

  describe "event_title/1" do
    test "returns event title", %{event: event} do
      assert "Toronto Mic Drop 7 : F* Cancer Edition" ==
               ElMocamboParser.event_title(event)
    end
  end

  describe "performers/1" do
    test "returns the event performers", %{event: event} do
      assert %Performers{
               headliner: "Toronto Mic Drop 7 : F* Cancer Edition",
               openers: []
             } == ElMocamboParser.performers(event)
    end
  end

  describe "event_date/1" do
    test "returns the event date", %{event: event} do
      assert ~D[2026-12-06] == ElMocamboParser.event_date(event)
    end
  end

  describe "additional_dates/1" do
    test "returns no additional dates", %{event: event} do
      assert [] == ElMocamboParser.additional_dates(event)
    end
  end

  describe "event_time/1" do
    test "returns the event start time", %{event: event} do
      assert ~T[18:30:00] == ElMocamboParser.event_time(event)
    end
  end

  describe "price/1" do
    test "returns the event price", %{event: event} do
      assert %Price{format: :unknown, lo: nil, hi: nil} ==
               ElMocamboParser.price(event)
    end
  end

  describe "age_restriction/1" do
    test "returns the event age restriction", %{event: event} do
      assert :unknown == ElMocamboParser.age_restriction(event)
    end
  end

  describe "ticket_url/1" do
    test "returns the event ticket url", %{event: event} do
      assert "https://www.eventbrite.com/e/toronto-mic-drop-7-f-cancer-edition-tickets-2001889856450?aff=JRDN" ==
               ElMocamboParser.ticket_url(event)
    end

    # An event that leaves the Website field empty labels its ticket link in the
    # description instead, alongside unrelated links such as a trailer.
    test "falls back to the labelled link in the description", %{event: event} do
      description = """
      <p>Watch the <a href="https://www.youtube.com/watch?v=abc">trailer</a>.</p>
      <p><a href="https://ticketscene.ca/events/57134/">GET TICKETS HERE!</a></p>
      """

      assert "https://ticketscene.ca/events/57134/" ==
               ElMocamboParser.ticket_url(%{
                 event
                 | "website" => "",
                   "description" => description
               })
    end

    test "returns nil when the description has no labelled ticket link", %{event: event} do
      description =
        ~s(<p>Watch the <a href="https://www.youtube.com/watch?v=abc">trailer</a>.</p>)

      assert nil ==
               ElMocamboParser.ticket_url(%{
                 event
                 | "website" => "",
                   "description" => description
               })
    end

    test "returns nil when there's no website or description", %{event: event} do
      assert nil == ElMocamboParser.ticket_url(%{event | "website" => "", "description" => ""})
    end
  end

  describe "details_url/1" do
    test "returns the event details url", %{event: event} do
      assert "https://elmocambo.com/event/toronto-mic-drop-7-f-cancer-edition/" ==
               ElMocamboParser.details_url(event)
    end
  end
end
