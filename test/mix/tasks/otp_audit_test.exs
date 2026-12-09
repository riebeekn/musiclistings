defmodule Mix.Tasks.Otp.AuditTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Otp.Audit

  defp advisory(entries) do
    %{
      "vulnerabilities" => [
        # erts/ssl entries use application versions, which must be ignored
        %{
          "package" => %{"ecosystem" => "otp", "name" => "erts"},
          "vulnerable_version_range" => ">= 0.1",
          "patched_versions" => ""
        }
        | Enum.map(entries, fn {range, patched} ->
            %{
              "package" => %{"ecosystem" => "", "name" => "OTP"},
              "vulnerable_version_range" => range,
              "patched_versions" => patched
            }
          end)
      ]
    }
  end

  describe "affected?/2" do
    # CVE-2026-133565
    setup do
      %{
        packet_4:
          advisory([
            {">= 27.3.4.17", "27.3.4.21"},
            {">= 28.5.0.6", "28.5.0.10"},
            {">= 29.0.6", "29.2"}
          ]),
        # CVE-2026-128875: an unpatched range on an end-of-life line
        inet_drv:
          advisory([
            {">= 26.2.5.3", ""},
            {">= 27.1", "27.3.4.21, 28.5.0.10, 29.2"}
          ])
      }
    end

    test "flags a version in a vulnerable range below its line's patch", ctx do
      assert Audit.affected?(ctx.packet_4, "29.1.3")
      assert Audit.affected?(ctx.packet_4, "28.5.0.9")
      assert Audit.affected?(ctx.inet_drv, "29.1.3")
      assert Audit.affected?(ctx.inet_drv, "26.2.5.4")
    end

    test "passes a version at or past its line's patch", ctx do
      refute Audit.affected?(ctx.packet_4, "29.2")
      refute Audit.affected?(ctx.packet_4, "29.2.1")
      refute Audit.affected?(ctx.packet_4, "28.5.0.10")
      refute Audit.affected?(ctx.inet_drv, "29.2")
    end

    test "passes a version below the vulnerable range", ctx do
      refute Audit.affected?(ctx.packet_4, "29.0.5")
      refute Audit.affected?(ctx.inet_drv, "26.2.5.2")
      # 27.0 branched before the bug was introduced on the 26 line
      refute Audit.affected?(ctx.inet_drv, "27.0")
    end

    test "passes a release line newer than every patch", ctx do
      refute Audit.affected?(ctx.packet_4, "30.0")
    end

    test "handles ranges without a space after the operator" do
      advisory = advisory([{">=17.0", "29.1.3, 28.5.0.9"}])

      assert Audit.affected?(advisory, "29.1.2")
      refute Audit.affected?(advisory, "29.1.3")
    end
  end
end
