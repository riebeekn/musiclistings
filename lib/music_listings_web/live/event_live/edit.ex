defmodule MusicListingsWeb.EventLive.Edit do
  use MusicListingsWeb, :live_view
  use Goal

  import MusicListingsWeb.EventFormComponents

  alias MusicListings.Parsing.ParseHelpers
  alias MusicListingsUtilities.DateHelpers
  alias MusicListingsWeb.SEO

  @age_restriction_options [
    {"Unknown", "unknown"},
    {"All Ages", "all_ages"},
    {"18+", "eighteen_plus"},
    {"19+", "nineteen_plus"}
  ]

  @impl true
  def mount(_params, _session, socket) do
    socket
    |> assign(:age_restriction_options, @age_restriction_options)
    |> ok()
  end

  @impl true
  def handle_params(params, _uri, socket) do
    with {:ok, %{id: id}} <- validate(:show, params),
         {:ok, event} <- MusicListings.fetch_event(id) do
      form_params = %{
        title: event.title,
        openers: Enum.join(event.openers, "\n"),
        date: event.date,
        time: event.time && DateHelpers.format_time(event.time),
        price: price_text(event),
        age_restriction: to_string(event.age_restriction),
        ticket_url: event.ticket_url,
        details_url: event.details_url,
        # Starts ticked, as otherwise the next crawl would undo the edit.
        locked_from_updates?: true
      }

      socket
      |> assign(:page_title, "Edit Event")
      |> assign(:event, event)
      |> assign(:form, to_form(changeset(:edit, form_params), as: :event))
      |> assign_hints(form_params.time, form_params.price)
      |> noreply()
    else
      _error ->
        socket
        |> put_flash(:error, "Event not found")
        |> push_navigate(to: ~p"/events")
        |> noreply()
    end
  end

  @impl true
  def handle_event("validate", %{"event" => params}, socket) do
    changeset =
      :edit
      |> changeset(params)
      |> Map.put(:action, :validate)

    socket
    |> assign(:form, to_form(changeset, as: :event))
    |> assign_hints(params["time"], params["price"])
    |> noreply()
  end

  @impl true
  def handle_event(
        "save",
        %{"event" => params},
        %{assigns: %{current_user: current_user, event: event}} = socket
      ) do
    with {:ok, form_attrs} <- validate(:edit, params),
         {:ok, time, price} <- parse_time_and_price(params),
         {:ok, updated_event} <-
           MusicListings.update_event(
             current_user,
             event.id,
             event_attrs(form_attrs, time, price)
           ) do
      # A full redirect, as the event page is in another live_session.
      socket
      |> put_flash(:info, "Event updated")
      |> redirect(to: SEO.event_path(updated_event))
      |> noreply()
    else
      {:error, %Ecto.Changeset{} = changeset} ->
        socket
        |> assign(:form, to_form(changeset, as: :event))
        |> assign_hints(params["time"], params["price"])
        |> noreply()

      {:error, _reason} ->
        socket
        |> put_flash(:error, "Could not update event")
        |> noreply()
    end
  end

  @impl true
  def handle_event("cancel", _params, socket) do
    socket
    |> push_navigate(to: SEO.event_path(socket.assigns.event))
    |> noreply()
  end

  # The event is live, so an unreadable time or price is an error rather than left blank.
  defp parse_time_and_price(params) do
    time = ParseHelpers.time_from_time_string(params["time"])
    price = parse_price(params["price"])

    changeset =
      :edit
      |> changeset(params)
      |> add_error_if(params["time"] != "" and is_nil(time), :time, "is not a time")
      |> add_error_if(
        params["price"] != "" and price.format == :unknown,
        :price,
        "is not a price"
      )

    if changeset.valid?,
      do: {:ok, time, price},
      else: {:error, Map.put(changeset, :action, :validate)}
  end

  defp add_error_if(changeset, true, field, message),
    do: Ecto.Changeset.add_error(changeset, field, message)

  defp add_error_if(changeset, false, _field, _message), do: changeset

  defp event_attrs(form_attrs, time, price) do
    %{
      title: form_attrs.title,
      openers: split_openers(form_attrs[:openers]),
      date: form_attrs.date,
      time: time,
      price_format: price.format,
      price_lo: price.lo,
      price_hi: price.hi,
      age_restriction: form_attrs.age_restriction,
      ticket_url: trim(form_attrs[:ticket_url]),
      details_url: trim(form_attrs[:details_url]),
      locked_from_updates?: form_attrs.locked_from_updates?
    }
  end

  # Pasted links, and some crawled ones, have spaces around them.
  defp trim(nil), do: nil
  defp trim(url), do: String.trim(url)

  # One per line, as an act's name can contain a comma.
  defp split_openers(nil), do: []

  defp split_openers(openers) do
    openers
    |> String.split("\n")
    |> Enum.map(&String.trim/1)
    |> Enum.reject(&(&1 == ""))
  end

  # Writes a stored price so that parse_price/1 reads the same one back.
  defp price_text(%{price_format: :unknown}), do: nil
  defp price_text(%{price_format: :free}), do: "Free"
  defp price_text(%{price_format: :pwyc}), do: "PWYC"
  defp price_text(%{price_format: :variable} = event), do: amounts_text(event) <> "+"
  defp price_text(event), do: amounts_text(event)

  defp amounts_text(%{price_lo: lo, price_hi: hi}) do
    if Decimal.equal?(lo, hi), do: "$#{lo}", else: "$#{lo} - $#{hi}"
  end

  defp assign_hints(socket, time, price) do
    socket
    |> assign(:time_hint, time_hint(time, "⚠ Couldn't parse this time"))
    |> assign(:price_hint, price_hint(price, "⚠ Couldn't parse this price"))
  end

  defparams :show do
    required(:id, :integer, min: 1)
  end

  defparams :edit do
    required(:title, :string, max: 255)
    optional(:openers, :string)
    required(:date, :date)
    optional(:time, :string)
    optional(:price, :string)

    required(:age_restriction, :enum,
      values: ["unknown", "all_ages", "eighteen_plus", "nineteen_plus"]
    )

    optional(:ticket_url, :string, format: ~r/\A\s*https?:\/\/\S+\s*\z/i, max: 2048)
    optional(:details_url, :string, format: ~r/\A\s*https?:\/\/\S+\s*\z/i, max: 2048)
    required(:locked_from_updates?, :boolean)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-xl mx-auto">
      <.page_header header="Edit Event" description={@event.venue.name} />

      <.simple_form for={@form} id="event-form" phx-change="validate" phx-submit="save" class="mt-6">
        <.input field={@form[:title]} type="text" label="Event Title" />
        <.input field={@form[:openers]} type="textarea" label="Openers (optional, one per line)" />
        <.input field={@form[:date]} type="date" label="Date" />
        <.input field={@form[:time]} type="text" label="Time (optional)" />
        <.field_hint hint={@time_hint} />
        <.input field={@form[:price]} type="text" label="Price (optional)" />
        <.field_hint hint={@price_hint} />
        <.input
          field={@form[:age_restriction]}
          type="select"
          label="Age Restriction"
          options={@age_restriction_options}
        />
        <.input field={@form[:ticket_url]} type="text" label="Ticket URL (optional)" />
        <.input field={@form[:details_url]} type="text" label="Details URL (optional)" />
        <.input
          field={@form[:locked_from_updates?]}
          type="checkbox"
          label="Lock this event, so that crawls don't overwrite these changes"
        />
        <:actions>
          <.button type="button" phx-click="cancel">Cancel</.button>
          <.submit_button phx-disable-with="Saving...">Save</.submit_button>
        </:actions>
      </.simple_form>
    </div>
    """
  end
end
