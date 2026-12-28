defmodule MusicListings.CredoChecks.DirectMeeseeksUsage do
  use Credo.Check,
    id: "ML0001",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Meeseeks should only be used through `MusicListings.Parsing.Selectors`, so HTML handling
      stays in one place.

          # not preferred
          event |> Meeseeks.one(css(".title")) |> Meeseeks.text()

          # preferred
          Selectors.text(event, css(".title"))

      If `Selectors` is missing something, add a function to it. `import Meeseeks.CSS` (for
      `css/1`) and references in typespecs are allowed.
      """
    ]

  @typespec_attributes [:type, :typep, :opaque, :spec, :callback, :macrocallback]

  @impl true
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)

    Credo.Code.prewalk(source_file, &walk/2, ctx).issues
  end

  # Returning nil stops the walk from descending into the allowed forms
  defp walk({:@, _meta, [{attribute, _attribute_meta, _args}]}, ctx)
       when attribute in @typespec_attributes do
    {nil, ctx}
  end

  defp walk({:import, _meta, [{:__aliases__, _alias_meta, [:Meeseeks, :CSS]} | _opts]}, ctx) do
    {nil, ctx}
  end

  defp walk({:__aliases__, meta, [:Meeseeks | _rest] = module}, ctx) do
    {nil, put_issue(ctx, issue_for(ctx, meta, Credo.Code.Name.full(module)))}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp issue_for(ctx, meta, trigger) do
    format_issue(ctx,
      message: "Use MusicListings.Parsing.Selectors rather than #{trigger} directly.",
      trigger: trigger,
      line_no: meta[:line],
      column: meta[:column]
    )
  end
end
