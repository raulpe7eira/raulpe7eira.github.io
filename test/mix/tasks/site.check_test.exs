defmodule Mix.Tasks.Site.CheckTest do
  use ExUnit.Case

  alias Mix.Tasks.Site.Check

  @moduletag :tmp_dir

  setup do
    Mix.shell(Mix.Shell.Process)
    on_exit(fn -> Mix.shell(Mix.Shell.IO) end)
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
  end
end
