defmodule Mix.Tasks.Otp.Audit do
  @shortdoc "Checks the Erlang/OTP version against OTP security advisories"

  @moduledoc """
  Checks the Erlang/OTP version against Erlang/OTP's security advisories.

  `mix hex.audit` and `mix deps.audit` only cover Hex packages, so neither reports a
  vulnerability in OTP itself (erts, ssl, public_key, inets, ...). This task reads the
  advisories the OTP team publishes on GitHub
  (https://github.com/erlang/otp/security/advisories) and fails if one affects:

    * the OTP version running this task (from `.tool-versions` locally and in CI), and
    * the `OTP_VERSION` the `Dockerfile` builds production with.

  Set `GITHUB_TOKEN` to raise GitHub's API rate limit (60 requests an hour without one).

  To acknowledge an advisory that can't be acted on yet, add its CVE or GHSA id to
  `.otp_audit_ignore`, one per line.

  Usage: mix otp.audit
  """
  use Mix.Task

  @advisories_url "https://api.github.com/repos/erlang/otp/security-advisories"
  @ignore_file ".otp_audit_ignore"
  @per_page 100

  @impl true
  def run(_args) do
    {:ok, _apps} = Application.ensure_all_started(:req)

    advisories = fetch_advisories() |> Enum.reject(&ignored?(&1, ignore_list()))

    results =
      for {label, version} <- versions_to_check() do
        {label, version, Enum.filter(advisories, &affected?(&1, version))}
      end

    Enum.each(results, &report/1)

    if Enum.any?(results, fn {_label, _version, found} -> found != [] end) do
      Mix.raise("Found Erlang/OTP security advisories")
    end
  end

  @doc """
  Whether `advisory` (as the GitHub security advisories API returns it) affects the OTP
  `version`.

  Each advisory lists vulnerable ranges and patched versions for the `OTP` package, with the
  patched versions spanning several release lines (e.g. `27.3.4.21, 28.5.0.10, 29.2`). A
  version is unaffected if it is at or past the patch on its own release line, or on a newer
  release line than any patch (the fix shipped before that line was released). Otherwise it is
  affected if it falls in the vulnerable range listed for its release line.
  """
  @spec affected?(map(), String.t()) :: boolean()
  def affected?(advisory, version) do
    entries =
      advisory
      |> Map.get("vulnerabilities", [])
      |> Enum.filter(&(get_in(&1, ["package", "name"]) == "OTP"))

    version = parse_version(version)

    patched =
      entries
      |> Enum.flat_map(&String.split(&1["patched_versions"] || "", ",", trim: true))
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))
      |> Enum.map(&parse_version/1)

    ranges = Enum.map(entries, &(&1["vulnerable_version_range"] || ""))

    not patched?(version, patched) and
      ranges |> ranges_for_line(version) |> Enum.any?(&in_range?(version, &1))
  end

  # Each range covers one release line from its lower bound (`>= 28.5.0.6`), so a version is
  # matched against the ranges starting on the closest line at or below its own: 29.0.5 against
  # `>= 29.0.6`, not `>= 27.3.4.17`; 29.1.3 against `>= 27.1` when no 28 or 29 range is listed.
  defp ranges_for_line(ranges, [major | _rest]) do
    by_line =
      ranges
      |> Enum.map(&{range_major(&1), &1})
      |> Enum.filter(fn {line, _range} -> line != nil and line <= major end)

    case by_line do
      [] ->
        []

      _ranges ->
        closest = by_line |> Enum.map(&elem(&1, 0)) |> Enum.max()
        for {^closest, range} <- by_line, do: range
    end
  end

  defp range_major(range) do
    case Regex.run(~r/(\d+)/, range) do
      [_match, major] -> String.to_integer(major)
      nil -> nil
    end
  end

  defp patched?(_version, []), do: false

  defp patched?([major | _rest] = version, patched) do
    Enum.any?(patched, fn [patch_major | _rest] = patch ->
      patch_major == major and compare(version, patch) != :lt
    end) or major > patched |> Enum.map(&hd/1) |> Enum.max()
  end

  defp in_range?(version, range) do
    clauses = range |> String.split(",", trim: true) |> Enum.map(&String.trim/1)

    clauses != [] and Enum.all?(clauses, &satisfies?(version, &1))
  end

  defp satisfies?(version, clause) do
    case Regex.run(~r/^(>=|<=|>|<|=)?\s*([\d.]+)$/, clause) do
      [_match, op, bound] -> compare_op(op, compare(version, parse_version(bound)))
      nil -> false
    end
  end

  defp compare_op(">=", result), do: result != :lt
  defp compare_op(">", result), do: result == :gt
  defp compare_op("<=", result), do: result != :gt
  defp compare_op("<", result), do: result == :lt
  defp compare_op(_eq, result), do: result == :eq

  defp parse_version(version) do
    version |> String.trim() |> String.split(".") |> Enum.map(&String.to_integer/1)
  end

  # Compares component by component, treating missing trailing components as 0.
  defp compare(a, b) do
    length = max(length(a), length(b))
    pad = fn v -> v ++ List.duplicate(0, length - length(v)) end

    case {pad.(a), pad.(b)} do
      {same, same} -> :eq
      {a, b} when a < b -> :lt
      _greater -> :gt
    end
  end

  defp versions_to_check do
    running = [{"running OTP", running_otp_version()}]

    dockerfile =
      with {:ok, contents} <- File.read("Dockerfile"),
           [_match, version] <- Regex.run(~r/^ARG OTP_VERSION=(\S+)/m, contents) do
        [{"Dockerfile OTP_VERSION", version}]
      else
        _missing -> []
      end

    Enum.uniq_by(running ++ dockerfile, fn {_label, version} -> version end)
  end

  defp running_otp_version do
    [:code.root_dir(), "releases", System.otp_release(), "OTP_VERSION"]
    |> Path.join()
    |> File.read!()
    |> String.trim()
  end

  defp fetch_advisories(page \\ 1) do
    headers =
      case System.get_env("GITHUB_TOKEN") do
        token when token in [nil, ""] -> []
        token -> [authorization: "Bearer #{token}"]
      end

    response =
      Req.get!(@advisories_url,
        params: [per_page: @per_page, page: page],
        headers: [accept: "application/vnd.github+json"] ++ headers,
        retry: :transient
      )

    case response do
      %{status: 200, body: advisories} when length(advisories) == @per_page ->
        advisories ++ fetch_advisories(page + 1)

      %{status: 200, body: advisories} ->
        advisories

      %{status: status, body: body} ->
        Mix.raise("Could not fetch Erlang/OTP advisories (HTTP #{status}): #{inspect(body)}")
    end
  end

  defp ignore_list do
    case File.read(@ignore_file) do
      {:ok, contents} ->
        contents
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == "" or String.starts_with?(&1, "#")))
        |> MapSet.new()

      {:error, _reason} ->
        MapSet.new()
    end
  end

  defp ignored?(advisory, ignore_list) do
    advisory["ghsa_id"] in ignore_list or advisory["cve_id"] in ignore_list
  end

  defp report({label, version, []}) do
    Mix.shell().info("#{label} #{version}: no Erlang/OTP security advisories found")
  end

  defp report({label, version, advisories}) do
    Mix.shell().error("#{label} #{version} is affected by:")

    advisories
    |> Enum.sort_by(& &1["published_at"], :desc)
    |> Enum.each(fn advisory ->
      Mix.shell().info("""
        #{advisory["cve_id"] || advisory["ghsa_id"]} (#{String.upcase(advisory["severity"] || "unknown")})
          #{String.trim(advisory["summary"] || "")}
          #{advisory["html_url"]}\
      """)
    end)
  end
end
