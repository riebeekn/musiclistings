defmodule MusicListings.AnalyticsTest do
  use MusicListings.DataCase, async: true

  alias MusicListings.Analytics
  alias MusicListings.Analytics.TelemetryHandler
  alias MusicListingsSchema.AnalyticsEvent
  alias MusicListingsUtilities.DateHelpers

  describe "record_event/2" do
    test "inserts an event with the given name and metadata" do
      assert {:ok, %AnalyticsEvent{} = event} =
               Analytics.record_event("test.event", %{"key" => "value"})

      assert event.name == "test.event"
      assert event.metadata == %{"key" => "value"}
      assert event.inserted_at
    end

    test "defaults metadata to an empty map" do
      assert {:ok, %AnalyticsEvent{metadata: %{}}} = Analytics.record_event("test.event")
    end
  end

  describe "counts/0" do
    test "returns totals grouped by event name" do
      Analytics.record_event("a")
      Analytics.record_event("a")
      Analytics.record_event("b")

      assert Analytics.counts() == %{"a" => 2, "b" => 1}
    end

    test "returns an empty map when there are no events" do
      assert Analytics.counts() == %{}
    end
  end

  describe "counts_between/2" do
    test "only counts events recorded within the half-open window" do
      record_at("in.window", ~U[2024-07-28 12:00:00Z])
      record_at("in.window", ~U[2024-07-30 12:00:00Z])
      # exactly at `from` is included, exactly at `to` is excluded
      record_at("edge.from", ~U[2024-07-25 00:00:00Z])
      record_at("edge.to", ~U[2024-08-01 00:00:00Z])
      # outside the window
      record_at("before.window", ~U[2024-07-20 12:00:00Z])

      counts =
        Analytics.counts_between(~U[2024-07-25 00:00:00Z], ~U[2024-08-01 00:00:00Z])

      assert counts == %{"in.window" => 2, "edge.from" => 1}
    end

    test "returns an empty map when nothing falls in the window" do
      record_at("event", ~U[2024-07-01 12:00:00Z])

      assert Analytics.counts_between(~U[2024-07-25 00:00:00Z], ~U[2024-08-01 00:00:00Z]) ==
               %{}
    end
  end

  describe "weekly_engagement/1" do
    @reference ~U[2024-08-01 12:00:00Z]

    test "totals ticket clicks and impressions for the trailing and prior 7-day windows" do
      # this week: [2024-07-25 12:00, 2024-08-01 12:00)
      record_at("event.ticket_link_shown", ~U[2024-07-26 12:00:00Z])
      record_at("event.ticket_link_shown", ~U[2024-07-30 12:00:00Z])
      record_at("event.ticket_link_shown", ~U[2024-07-31 12:00:00Z])
      record_at("event.ticket_click", ~U[2024-07-30 12:00:00Z])
      # other event names are ignored
      record_at("new_this_week.card_click", ~U[2024-07-30 12:00:00Z])
      record_at("event.resale_click", ~U[2024-07-30 12:00:00Z])

      # prior week: [2024-07-18 12:00, 2024-07-25 12:00)
      record_at("event.ticket_link_shown", ~U[2024-07-20 12:00:00Z])
      record_at("event.ticket_click", ~U[2024-07-20 12:00:00Z])
      record_at("event.ticket_click", ~U[2024-07-25 11:59:59Z])

      report = Analytics.weekly_engagement(@reference)

      assert report.period_end == @reference
      assert report.this_week_start == ~U[2024-07-25 12:00:00Z]
      assert report.prior_week_start == ~U[2024-07-18 12:00:00Z]
      assert report.this_week == %{clicks: 1, impressions: 3}
      assert report.prior_week == %{clicks: 2, impressions: 1}
    end

    test "averages the four weeks before this week as a baseline" do
      # baseline: [2024-06-27 12:00, 2024-07-25 12:00)
      record_at("event.ticket_click", ~U[2024-06-27 12:00:00Z])
      record_at("event.ticket_click", ~U[2024-07-05 12:00:00Z])
      record_at("event.ticket_click", ~U[2024-07-20 12:00:00Z])
      for _impression <- 1..10, do: record_at("event.ticket_link_shown", ~U[2024-07-10 12:00:00Z])
      # before the baseline, and within this week - both excluded
      record_at("event.ticket_click", ~U[2024-06-27 11:59:59Z])
      record_at("event.ticket_click", ~U[2024-07-30 12:00:00Z])

      report = Analytics.weekly_engagement(@reference)

      assert report.baseline_weeks == 4
      assert report.baseline == %{clicks: 0.75, impressions: 2.5}
    end

    test "ranks this week's ticket clicks by venue and by event" do
      horseshoe = insert(:venue, name: "Venue A")
      lees = insert(:venue, name: "Venue B")
      headliner = insert(:event, venue: horseshoe, title: "Headliner", date: ~D[2024-08-10])
      opener = insert(:event, venue: horseshoe, title: "Opener", date: ~D[2024-08-05])
      indie = insert(:event, venue: lees, title: "Indie", date: ~D[2024-08-03])

      click(headliner, ~U[2024-07-30 12:00:00Z])
      click(headliner, ~U[2024-07-30 13:00:00Z])
      click(opener, ~U[2024-07-30 12:00:00Z])
      click(indie, ~U[2024-07-31 12:00:00Z])
      # prior week - not ranked
      click(indie, ~U[2024-07-20 12:00:00Z])
      click(indie, ~U[2024-07-20 13:00:00Z])
      # an id that matches no event (it comes from the client) is skipped, not raised on
      record_at("event.ticket_click", ~U[2024-07-30 12:00:00Z], %{"event_id" => "not-an-id"})

      report = Analytics.weekly_engagement(@reference)

      assert report.top_venues == [
               %{venue_name: "Venue A", clicks: 3},
               %{venue_name: "Venue B", clicks: 1}
             ]

      assert [
               %{title: "Headliner", venue_name: "Venue A", clicks: 2, date: ~D[2024-08-10]},
               # tied on clicks - the sooner show first
               %{title: "Indie", venue_name: "Venue B", clicks: 1},
               %{title: "Opener", venue_name: "Venue A", clicks: 1}
             ] = report.top_events

      assert hd(report.top_events).id == headliner.id
    end

    test "reports the prior week's and each baseline week's top event clicks" do
      venue = insert(:venue)
      big = insert(:event, venue: venue)
      small = insert(:event, venue: venue)

      # prior week [07-18 12:00, 07-25 12:00) - also the last baseline week
      for _click <- 1..3, do: click(big, ~U[2024-07-20 12:00:00Z])
      click(small, ~U[2024-07-20 12:00:00Z])
      # first baseline week [06-27 12:00, 07-04 12:00)
      click(small, ~U[2024-06-28 12:00:00Z])
      click(big, ~U[2024-06-28 12:00:00Z])
      click(small, ~U[2024-06-29 12:00:00Z])
      # this week - not counted
      for _click <- 1..5, do: click(big, ~U[2024-07-30 12:00:00Z])

      report = Analytics.weekly_engagement(@reference)

      assert report.prior_week_top_event_clicks == 3
      # (2 + 0 + 0 + 3) / 4
      assert report.baseline_top_event_clicks == 1.25
    end

    test "has no top event clicks when nothing was clicked" do
      report = Analytics.weekly_engagement(@reference)

      assert report.prior_week_top_event_clicks == 0
      assert report.baseline_top_event_clicks == 0.0
    end

    test "reports current ticket-link coverage of upcoming events" do
      insert(:event, date: ~D[2099-01-01])
      insert(:event, date: ~D[2099-01-02], ticket_url: nil)
      insert(:event, date: ~D[2099-01-03], ticket_url: "")
      # deleted or past - excluded
      insert(:event, date: ~D[2099-01-04], deleted_at: ~U[2024-07-01 00:00:00Z])
      insert(:event, date: ~D[2000-01-01])

      report = Analytics.weekly_engagement(@reference)

      assert report.ticket_coverage == %{total: 3, with_ticket_link: 1}
    end

    test "compares coverage against the last snapshot at least six days old" do
      record_at("weekly.ticket_coverage", ~U[2024-07-18 12:00:00Z], %{
        "total" => 100,
        "with_ticket_link" => 50
      })

      record_at("weekly.ticket_coverage", ~U[2024-07-25 12:00:00Z], %{
        "total" => 200,
        "with_ticket_link" => 150
      })

      # saved by a retry of this same report - ignored
      record_at("weekly.ticket_coverage", ~U[2024-08-01 11:00:00Z], %{
        "total" => 1,
        "with_ticket_link" => 1
      })

      report = Analytics.weekly_engagement(@reference)

      assert report.prior_ticket_coverage == %{total: 200, with_ticket_link: 150}
    end

    test "has no prior coverage before the first snapshot is saved" do
      report = Analytics.weekly_engagement(@reference)

      assert report.prior_ticket_coverage == nil
      assert report.coverage_drops == nil
    end

    test "reports current ticket-link coverage per venue" do
      venue_a = insert(:venue, name: "Venue A")
      venue_b = insert(:venue, name: "Venue B")
      insert(:event, venue: venue_a, date: ~D[2099-01-01])
      insert(:event, venue: venue_a, date: ~D[2099-01-02], ticket_url: nil)
      insert(:event, venue: venue_b, date: ~D[2099-01-03], ticket_url: "")
      # past - excluded, so a venue with only past events isn't listed
      insert(:event, venue: insert(:venue, name: "Venue C"), date: ~D[2000-01-01])

      report = Analytics.weekly_engagement(@reference)

      assert report.ticket_coverage_by_venue == [
               %{venue_id: venue_a.id, venue_name: "Venue A", total: 2, with_ticket_link: 1},
               %{venue_id: venue_b.id, venue_name: "Venue B", total: 1, with_ticket_link: 0}
             ]
    end

    test "lists venues whose coverage fell by 10 pts or more, biggest fall first" do
      # now: linked / upcoming events
      falling = venue_with_events("Falling", 10, 4)
      steep = venue_with_events("Steep", 10, 0)
      edge = venue_with_events("Edge", 10, 5)
      slight = venue_with_events("Slight", 100, 81)
      rising = venue_with_events("Rising", 10, 10)
      tiny = venue_with_events("Tiny", 4, 0)
      # new since the last report - nothing to compare
      _new = venue_with_events("New", 10, 0)

      record_at("weekly.ticket_coverage", ~U[2024-07-25 12:00:00Z], %{
        "total" => 0,
        "with_ticket_link" => 0,
        "venues" => %{
          # 80% -> 40%
          to_string(falling.id) => %{"total" => 10, "with_ticket_link" => 8},
          # 90% -> 0%
          to_string(steep.id) => %{"total" => 10, "with_ticket_link" => 9},
          # 60% -> 50%: exactly the threshold, listed
          to_string(edge.id) => %{"total" => 10, "with_ticket_link" => 6},
          # 90% -> 81%: 9 pts, not listed
          to_string(slight.id) => %{"total" => 100, "with_ticket_link" => 90},
          # rose - not listed
          to_string(rising.id) => %{"total" => 10, "with_ticket_link" => 5},
          # 4 upcoming events now - too few to judge
          to_string(tiny.id) => %{"total" => 10, "with_ticket_link" => 10}
        }
      })

      report = Analytics.weekly_engagement(@reference)

      assert report.coverage_drop_threshold == 0.10

      assert report.coverage_drops == [
               %{
                 venue_name: "Steep",
                 prior: %{total: 10, with_ticket_link: 9},
                 current: %{total: 10, with_ticket_link: 0}
               },
               %{
                 venue_name: "Falling",
                 prior: %{total: 10, with_ticket_link: 8},
                 current: %{total: 10, with_ticket_link: 4}
               },
               %{
                 venue_name: "Edge",
                 prior: %{total: 10, with_ticket_link: 6},
                 current: %{total: 10, with_ticket_link: 5}
               }
             ]
    end

    test "has no per-venue drops when the prior snapshot predates per-venue counts" do
      record_at("weekly.ticket_coverage", ~U[2024-07-25 12:00:00Z], %{
        "total" => 100,
        "with_ticket_link" => 50
      })

      report = Analytics.weekly_engagement(@reference)

      assert report.prior_ticket_coverage == %{total: 100, with_ticket_link: 50}
      assert report.coverage_drops == nil
    end
  end

  describe "record_ticket_coverage/1" do
    test "saves a snapshot the next report reads back" do
      venue = venue_with_events("Venue A", 10, 2)

      {:ok, _snapshot} =
        Analytics.record_ticket_coverage(%{total: 40, with_ticket_link: 30}, [
          %{venue_id: venue.id, venue_name: "Venue A", total: 10, with_ticket_link: 9}
        ])

      next_week = DateTime.add(DateHelpers.now(), 7, :day)
      report = Analytics.weekly_engagement(next_week)

      assert report.prior_ticket_coverage == %{total: 40, with_ticket_link: 30}

      assert report.coverage_drops == [
               %{
                 venue_name: "Venue A",
                 prior: %{total: 10, with_ticket_link: 9},
                 current: %{total: 10, with_ticket_link: 2}
               }
             ]
    end
  end

  describe "telemetry handler persists rows" do
    test "detail-page ticket_link_shown event stores the event id" do
      TelemetryHandler.handle_event(
        [:music_listings, :event, :ticket_link_shown],
        %{},
        %{event_id: "42"},
        nil
      )

      assert [
               %AnalyticsEvent{
                 name: "event.ticket_link_shown",
                 metadata: %{"event_id" => "42"}
               }
             ] = Repo.all(AnalyticsEvent)
    end

    test "detail-page ticket_click event stores the event id" do
      TelemetryHandler.handle_event(
        [:music_listings, :event, :ticket_click],
        %{},
        %{event_id: "42"},
        nil
      )

      assert [
               %AnalyticsEvent{
                 name: "event.ticket_click",
                 metadata: %{"event_id" => "42"}
               }
             ] = Repo.all(AnalyticsEvent)
    end
  end

  defp click(event, inserted_at) do
    record_at("event.ticket_click", inserted_at, %{"event_id" => to_string(event.id)})
  end

  # Inserts an analytics event stamped at a specific `inserted_at` (record_event/2
  # always stamps "now", so we set the timestamp explicitly for window tests).
  # A venue with `total` upcoming events, `with_ticket_link` of them linked.
  defp venue_with_events(name, total, with_ticket_link) do
    venue = insert(:venue, name: name)

    for n <- 1..total do
      ticket_url = if n <= with_ticket_link, do: "https://tickets.example.com/#{n}"
      insert(:event, venue: venue, date: Date.add(~D[2099-01-01], n), ticket_url: ticket_url)
    end

    venue
  end

  defp record_at(name, %DateTime{} = inserted_at, metadata \\ %{}) do
    Repo.insert!(%AnalyticsEvent{name: name, metadata: metadata, inserted_at: inserted_at})
  end
end
