defmodule MusicListings.Parsing.VenueParsers.BaseParsers.OneDuckParserTest do
  use ExUnit.Case, async: true

  alias MusicListings.Parsing.VenueParsers.BaseParsers.OneDuckParser

  defp card(id, title, categories, date) do
    """
    <article class="event" id="event-#{id}" data-categories="#{categories}">
      <h2 class="event__title"><a href="https://controlcenter.oneduck.ca/embed/events/venue/#{id}">#{title}</a></h2>
      <div class="event__date">#{date}</div>
    </article>
    """
  end

  @filters """
  <nav class="filter">
    <button type="button" class="filter__btn" data-category="">All</button>
    <button type="button" class="filter__btn" data-category="4">Live Music</button>
    <button type="button" class="filter__btn" data-category="5">Trivia</button>
  </nav>
  """

  describe "source_url/1" do
    test "returns the widget's page for the venue" do
      assert "https://controlcenter.oneduck.ca/embed/events/hemingways" ==
               OneDuckParser.source_url("hemingways")
    end
  end

  describe "events/1" do
    test "names each event's categories" do
      html =
        @filters <>
          card(1, "Band", "4", "Friday, Dec 18 · 7:00 pm – 11:00 pm") <>
          card(2, "Trivia & Tunes", "4 5", "Friday, Dec 18 · 7:00 pm – 11:00 pm") <>
          card(3, "Boxing", "", "Friday, Dec 18 · 7:00 pm – 11:00 pm")

      assert [["Live Music"], ["Live Music", "Trivia"], []] ==
               html |> OneDuckParser.events() |> Enum.map(& &1.categories)
    end

    test "skips closed notices and unreadable dates" do
      html =
        card(1, "CLOSED", "", "Friday, Dec 25 · 12:00 am – 11:45 pm") <>
          card(2, "Band", "", "Date TBA") <>
          card(3, "Other Band", "", "Saturday, Dec 26 · 9:00 pm – 11:00 pm")

      assert ["Other Band"] == html |> OneDuckParser.events() |> Enum.map(& &1.title)
    end

    test "reads full and abbreviated weekdays, with or without a year" do
      html =
        card(1, "A", "", "Friday, Dec 18 · 7:00 pm – 11:00 pm") <>
          card(2, "B", "", "Fri, Jan 8, 2027 · 9:30 pm – Sat, Jan 9, 2027 · 1:00 am")

      assert [{~D[2024-12-18], ~T[19:00:00]}, {~D[2027-01-08], ~T[21:30:00]}] ==
               html |> OneDuckParser.events() |> Enum.map(&{&1.date, &1.time})
    end
  end

  describe "event_id/2" do
    test "prefixes the widget's id with the venue name" do
      [event] =
        "Friday, Dec 18 · 7:00 pm – 11:00 pm"
        |> then(&card(43, "Band", "", &1))
        |> OneDuckParser.events()

      assert "pilot_oneduck_43" == OneDuckParser.event_id("pilot", event)
    end
  end
end
