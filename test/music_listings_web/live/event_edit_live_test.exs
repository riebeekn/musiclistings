defmodule MusicListingsWeb.EventEditLiveTest do
  use MusicListingsWeb.ConnCase, async: true

  import MusicListings.AccountsFixtures
  import Phoenix.LiveViewTest

  alias MusicListings.Repo
  alias MusicListingsWeb.SEO

  setup do
    event =
      insert(:event,
        title: "Dream Theater",
        headliner: "Dream Theater",
        openers: ["Haken"],
        date: ~D[2026-06-01],
        price_format: :range,
        price_lo: Decimal.new("40"),
        price_hi: Decimal.new("70")
      )

    %{event: event, edit_path: SEO.event_path(event) <> "/edit"}
  end

  describe "when not an admin" do
    test "redirects an anonymous visitor to log in", %{conn: conn, edit_path: edit_path} do
      assert {:error, {:redirect, %{to: "/users/log_in"}}} = live(conn, edit_path)
    end

    test "redirects a regular user to the events page", %{conn: conn, edit_path: edit_path} do
      conn = log_in_user(conn, regular_user_fixture())

      assert {:error, {:redirect, %{to: "/events"}}} = live(conn, edit_path)
    end

    test "shows no edit links", %{conn: conn, event: event, edit_path: edit_path} do
      for path <- ["/events", "/events/venue/#{event.venue_id}", SEO.event_path(event)] do
        {:ok, view, _html} = live(conn, path)
        refute has_element?(view, ~s(a[href="#{edit_path}"]))
      end
    end
  end

  describe "when logged in as an admin" do
    setup :register_and_log_in_user

    test "the listings, venue and event pages link to the form", %{
      conn: conn,
      event: event,
      edit_path: edit_path
    } do
      for path <- ["/events", "/events/venue/#{event.venue_id}", SEO.event_path(event)] do
        {:ok, view, _html} = live(conn, path)
        assert has_element?(view, ~s(a[href="#{edit_path}"]), "Edit")
      end
    end

    test "fills in the form from the event, with the lock ticked", %{
      conn: conn,
      edit_path: edit_path
    } do
      {:ok, view, _html} = live(conn, edit_path)

      assert has_element?(view, ~s(input[name="event[title]"][value="Dream Theater"]))
      assert has_element?(view, ~s(textarea[name="event[openers]"]), "Haken")
      assert has_element?(view, ~s(input[name="event[time]"][value="8:00PM"]))
      assert has_element?(view, ~s(input[name="event[price]"][value="$40 - $70"]))
      assert has_element?(view, ~s(input[type="checkbox"][checked]))
    end

    test "saves the changes, locks the event and returns to its page", %{
      conn: conn,
      event: event,
      edit_path: edit_path
    } do
      {:ok, view, _html} = live(conn, edit_path)

      {:ok, conn} =
        view
        |> form("#event-form",
          event: %{
            title: "Dream Theater Live",
            openers: "Haken\n\n Earth, Wind & Fire ",
            time: "7:30 PM",
            price: "$25.50"
          }
        )
        |> render_submit()
        |> follow_redirect(conn, "/events/#{event.id}/dream-theater-live")

      html = html_response(conn, 200)
      assert html =~ "Event updated"
      assert html =~ "$25.50"

      updated = Repo.reload(event)
      assert updated.openers == ["Haken", "Earth, Wind & Fire"]
      assert updated.time == ~T[19:30:00]
      assert updated.price_format == :fixed
      assert updated.locked_from_updates?
    end

    test "leaves the event unlocked when the lock is unticked", %{
      conn: conn,
      event: event,
      edit_path: edit_path
    } do
      {:ok, view, _html} = live(conn, edit_path)

      view
      |> form("#event-form", event: %{title: "New Title", locked_from_updates?: "false"})
      |> render_submit()

      updated = Repo.reload(event)
      assert updated.title == "New Title"
      refute updated.locked_from_updates?
    end

    test "keeps every kind of price when it isn't edited", %{conn: conn} do
      prices = [
        {:unknown, nil, nil},
        {:free, nil, nil},
        {:pwyc, nil, nil},
        {:fixed, Decimal.new("12.50"), Decimal.new("12.50")},
        {:range, Decimal.new("10"), Decimal.new("20")},
        {:variable, Decimal.new("10"), Decimal.new("10")},
        {:variable, Decimal.new("10"), Decimal.new("20")}
      ]

      for {format, lo, hi} <- prices do
        event = insert(:event, price_format: format, price_lo: lo, price_hi: hi)
        {:ok, view, _html} = live(conn, SEO.event_path(event) <> "/edit")

        view |> form("#event-form", event: %{title: "New Title"}) |> render_submit()

        assert %{title: "New Title", price_format: ^format, price_lo: ^lo, price_hi: ^hi} =
                 Repo.reload(event)
      end
    end

    test "clears the optional fields", %{conn: conn, event: event, edit_path: edit_path} do
      {:ok, view, _html} = live(conn, edit_path)

      view
      |> form("#event-form",
        event: %{openers: "", time: "", price: "", ticket_url: "", details_url: ""}
      )
      |> render_submit()

      assert %{
               openers: [],
               time: nil,
               price_format: :unknown,
               price_lo: nil,
               price_hi: nil,
               ticket_url: nil,
               details_url: nil
             } = Repo.reload(event)
    end

    test "hints at how the price is read, and won't save one it can't read", %{
      conn: conn,
      event: event,
      edit_path: edit_path
    } do
      {:ok, view, _html} = live(conn, edit_path)

      assert view |> form("#event-form", event: %{price: "15-30"}) |> render_change() =~
               "→ $15 – $30"

      form = form(view, "#event-form", event: %{price: "cheap"})
      assert render_change(form) =~ "parse this price"
      assert render_submit(form) =~ "is not a price"
      assert Repo.reload(event).price_format == :range
    end

    test "hints at how the time is read, and won't save one it can't read", %{
      conn: conn,
      event: event,
      edit_path: edit_path
    } do
      {:ok, view, _html} = live(conn, edit_path)

      assert view |> form("#event-form", event: %{time: "12:30 AM"}) |> render_change() =~
               "→ Parses to 00:30"

      form = form(view, "#event-form", event: %{time: "late"})
      assert render_change(form) =~ "parse this time"
      assert render_submit(form) =~ "is not a time"
      assert Repo.reload(event).time == ~T[20:00:00]
    end

    test "keeps a time just after midnight when it isn't edited", %{conn: conn} do
      event = insert(:event, time: ~T[00:30:00])
      {:ok, view, _html} = live(conn, SEO.event_path(event) <> "/edit")

      view |> form("#event-form", event: %{title: "New Title"}) |> render_submit()

      assert %{title: "New Title", time: ~T[00:30:00]} = Repo.reload(event)
    end

    test "cancel returns to the event's page", %{conn: conn, event: event, edit_path: edit_path} do
      {:ok, view, _html} = live(conn, edit_path)

      view |> element("button", "Cancel") |> render_click()

      assert_redirect(view, SEO.event_path(event))
    end

    test "shows errors and doesn't save an invalid edit", %{
      conn: conn,
      event: event,
      edit_path: edit_path
    } do
      {:ok, view, _html} = live(conn, edit_path)

      html =
        view
        |> form("#event-form", event: %{title: "", ticket_url: "example.com/tickets"})
        |> render_submit()

      assert html =~ "can&#39;t be blank"
      assert html =~ "has invalid format"
      assert Repo.reload(event).title == "Dream Theater"
    end

    test "redirects when the event does not exist", %{conn: conn} do
      for id <- ["999999", "abc"] do
        assert {:error, {:live_redirect, %{to: "/events"}}} =
                 live(conn, "/events/#{id}/anything/edit")
      end
    end
  end
end
