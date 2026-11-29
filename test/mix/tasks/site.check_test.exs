defmodule Mix.Tasks.Site.CheckTest do
  use ExUnit.Case

  alias Mix.Tasks.Site.Check

  # Stand-ins for Site.Prumo.Cli: they report the call instead of downloading and running Prumo
  defmodule PassingPrumo do
    def run(root, args, ref) do
      send(self(), {:prumo, root, args, ref})
      :ok
    end
  end

  defmodule FailingPrumo do
    def run(root, _args, _ref), do: {:error, "Prumo found problems in #{root}/"}
  end

  @moduletag :tmp_dir

  setup do
    Mix.shell(Mix.Shell.Process)

    on_exit(fn ->
      Mix.shell(Mix.Shell.IO)
      Application.delete_env(:site, :prumo_cli)
    end)
  end

  describe "run/1" do
    test "reports up-to-date PDFs", %{tmp_dir: root} do
      Check.run(["--root", root, "--no-prumo"])
      assert_received {:mix_shell, :info, [_message]}
    end

    test "lists each stale PDF", %{tmp_dir: root} do
      pdf = Path.join(root, "downloads/raul-pereira-da-silva-resume-en-us.pdf")
      File.mkdir_p!(Path.dirname(pdf))
      File.write!(pdf, "%PDF-1.4 without a stamp")
      catch_error(Check.run(["--root", root, "--no-prumo"]))

      assert_received {:mix_shell, :error,
                       [
                         "downloads/raul-pereira-da-silva-resume-en-us.pdf: out of date, run `mix site.build`"
                       ]}
    end

    test "fails on a stale PDF", %{tmp_dir: root} do
      pdf = Path.join(root, "downloads/raul-pereira-da-silva-resume-en-us.pdf")
      File.mkdir_p!(Path.dirname(pdf))
      File.write!(pdf, "%PDF-1.4 without a stamp")

      assert_raise Mix.Error, fn -> Check.run(["--root", root, "--no-prumo"]) end
    end

    test "runs Prumo with the version and options of the CI workflow", %{tmp_dir: root} do
      Application.put_env(:site, :prumo_cli, PassingPrumo)
      Check.run(["--root", root])

      assert_received {:prumo, ^root, ["--host", "github-pages" | _rest], ref}
      assert ref =~ ~r/^[0-9a-f]{40}$/
    end

    test "fails when Prumo finds problems", %{tmp_dir: root} do
      Application.put_env(:site, :prumo_cli, FailingPrumo)

      assert_raise Mix.Error, ~r/Prumo found problems/, fn -> Check.run(["--root", root]) end
    end

    test "reports a stale PDF and Prumo's problems together", %{tmp_dir: root} do
      Application.put_env(:site, :prumo_cli, FailingPrumo)
      pdf = Path.join(root, "downloads/raul-pereira-da-silva-resume-en-us.pdf")
      File.mkdir_p!(Path.dirname(pdf))
      File.write!(pdf, "%PDF-1.4 without a stamp")

      assert_raise Mix.Error, ~r/1 stale PDF.*; Prumo found problems/, fn ->
        Check.run(["--root", root])
      end
    end
  end
end
