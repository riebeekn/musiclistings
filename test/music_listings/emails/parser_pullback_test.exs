defmodule MusicListings.Emails.ParserPullbackTest do
  use ExUnit.Case, async: true

  alias MusicListings.Emails.ParserPullback

  defp base_report(overrides) do
    Map.merge(
      %{
        reference: ~U[2024-08-01 12:00:00Z],
        lookback_days: 35,
        recent_crawls: 3,
        evaluated_count: 0,
        healthy_count: 0,
        flagged: [],
        awaiting: [],
        awaiting_count: 0
      },
      overrides
    )
  end

  defp flagged_venue(overrides) do
    Map.merge(
      %{
        venue_name: "The Phoenix",
        venue_website: "https://thephoenix.example",
        baseline_yield: 42,
        recent_yield: 0,
        drop_pct: 1.0,
        recent_errors: 0,
        recent_failures: %{},
        last_crawled_at: ~U[2024-07-31 09:00:00Z]
      },
      overrides
    )
  end

  describe "new_email/1" do
    test "addresses the email to the site admin from no-reply" do
      email = base_report(%{evaluated_count: 12, healthy_count: 12}) |> ParserPullback.new_email()

      admin_email = Application.get_env(:music_listings, :admin_email)
      assert email.to == [{"", admin_email}]
      assert {"Toronto Music Listings", "no-reply@torontomusiclistings.com"} = email.from
    end

    test "uses an all-clear subject when nothing is flagged" do
      email = base_report(%{evaluated_count: 12, healthy_count: 12}) |> ParserPullback.new_email()

      assert email.subject == "Parser Health — all clear (12 venues)"
      assert email.html_body =~ "no pullbacks detected"
    end

    test "summarises the flagged venue count in the subject" do
      report =
        base_report(%{
          evaluated_count: 12,
          healthy_count: 11,
          flagged: [flagged_venue(%{})]
        })

      email = ParserPullback.new_email(report)

      assert email.subject == "Parser Health — 1 venue may have pulled back"
    end

    test "renders the flagged venues table in the body" do
      report =
        base_report(%{
          evaluated_count: 12,
          healthy_count: 10,
          flagged: [
            flagged_venue(%{
              venue_name: "The Phoenix",
              venue_website: "https://thephoenix.example",
              drop_pct: 1.0
            }),
            flagged_venue(%{
              venue_name: "Horseshoe",
              venue_website: nil,
              baseline_yield: 18,
              recent_yield: 5,
              drop_pct: 0.72,
              recent_errors: 2
            })
          ]
        })

      email = ParserPullback.new_email(report)

      assert email.subject == "Parser Health — 2 venues may have pulled back"
      assert email.html_body =~ "The Phoenix"
      assert email.html_body =~ "Horseshoe"
      # A venue with a website links its name to that URL...
      assert email.html_body =~ ~s(<a href="https://thephoenix.example")
      # ...while a venue without one renders its name as plain text (no anchor).
      refute email.html_body =~ ~s(<a href="Horseshoe)
      # drop_pct 0.72 -> "72%"
      assert email.html_body =~ "72%"
      assert is_binary(email.text_body) and email.text_body != ""
    end

    test "breaks down a flagged venue's errors" do
      report =
        base_report(%{
          evaluated_count: 1,
          flagged: [
            flagged_venue(%{
              recent_errors: 4,
              recent_failures: %{fetch_error: 1, no_events_error: 2}
            })
          ]
        })

      email = ParserPullback.new_email(report)

      assert email.html_body =~ "2 no events"
      assert email.html_body =~ "1 fetch failed"
      assert email.html_body =~ "4 events failed"
      refute email.html_body =~ "page unreadable"
    end

    test "lists venues still building a baseline when any are awaiting" do
      report =
        base_report(%{
          evaluated_count: 12,
          healthy_count: 12,
          awaiting: ["New Venue", "Second Venue"],
          awaiting_count: 2
        })

      email = ParserPullback.new_email(report)

      assert email.html_body =~ "New Venue"
      assert email.html_body =~ "Second Venue"
      assert email.html_body =~ "building a"
    end
  end
end
