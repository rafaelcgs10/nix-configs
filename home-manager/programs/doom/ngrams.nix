# Option declaration only, kept separate so ./default.nix can stay a plain
# config attrset (a module may read an option that another module declares).
{ lib, ... }:

{
  options.languagetool.ngrams.enable = lib.mkOption {
    type = lib.types.bool;
    default = true;
    description = ''
      Fetch LanguageTool's English n-gram data and pass it to the
      LanguageTool server as `--languageModel`, which improves its
      confusion-pair checks.

      This is expensive: the archive is an 8.3 GiB download that unpacks to
      more, so the derivation needs well over 16 GiB of free space while it
      builds. On bbtablet (Surface Go, 108 GiB disk that sits around 93%
      full) it exhausted the disk mid-rebuild and failed the build with
      "No space left on device", taking the whole Emacs closure down with
      it. Set to false on any host without room to spare; LanguageTool then
      runs without the language model, which only weakens a subset of its
      checks.
    '';
  };
}
