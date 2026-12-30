{ config, pkgs, lib, ... }:

{
  imports = [
    # Keep this tablet profile intentionally small. The shared language,
    # bundle pulls in a large compiler/TeX stack, which leaves too little
    # headroom for nixos-rebuild switch on the Surface Go SSD.
    ../programs/doom/default.nix
    ../programs/zsh/default.nix
    ../programs/nvim/default.nix
    ../programs/graphical-apps/everyday.nix
    ../programs/non-arm/default.nix
    # nix-configs-autoupdate.nix is deliberately NOT imported here. It is the
    # other half of the unattended upgrade: a user timer that bumps, commits and
    # pushes flake.lock daily. system.autoUpgrade is forced off for this host in
    # nixos/bbtablet/hardware-configuration.nix, and leaving the lock bumps
    # running would push commits this tablet never builds. The other hosts still
    # update the lock, so bbtablet keeps receiving it -- just on a manual pull.
  ];

  # No LanguageTool n-grams here: the 8.3 GiB download does not fit on this
  # tablet (108 GiB disk, ~93% full) and exhausted it mid-rebuild.
  languagetool.ngrams.enable = false;

  home.file.".config/autostart/synology-drive.desktop" = {
    force = true;
    text = ''
      [Desktop Entry]
      Name=Synology Drive Client
      Comment=Synology Drive Client
      Exec=synology-drive start
      Icon=synology-drive
      Terminal=false
      Type=Application
      Categories=Network;FileTransfer;
    '';
  };

  home.file.".local/bin/art-touch" = {
    executable = true;
    force = true;
    text = ''
      #!${pkgs.runtimeShell}
      export GTK_OVERLAY_SCROLLING=0
      exec ART "$@"
    '';
  };

  home.file.".local/share/applications/art-touch.desktop" = {
    force = true;
    text = ''
      [Desktop Entry]
      Name=ART Touch
      Comment=ART raw image processor with always-visible scrollbars
      Exec=/home/rafael/.local/bin/art-touch %F
      Icon=ART
      Terminal=false
      Type=Application
      Categories=Graphics;Photography;
      MimeType=image/x-dcraw;image/tiff;image/jpeg;image/png;
    '';
  };

  # Keep only the ART knobs that matter for this low-power CPU-only tablet under
  # management. The rest of ~/.config/ART/options is intentionally left mutable
  # because ART stores recent folders, geometry, and other UI state there.
  home.activation.tuneArtForBbtablet = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    art_options="$HOME/.config/ART/options"
    if [ -f "$art_options" ]; then
      $DRY_RUN_CMD ${pkgs.gnused}/bin/sed -i \
        -e 's/^AdjusterMinDelay=.*/AdjusterMinDelay=200/' \
        -e 's/^AdjusterMaxDelay=.*/AdjusterMaxDelay=500/' \
        -e 's/^PreviewDemosaicFromSidecar=.*/PreviewDemosaicFromSidecar=0/' \
        -e 's/^DenoiseZoomedOut=.*/DenoiseZoomedOut=false/' \
        -e 's/^HideTPVScrollbar=.*/HideTPVScrollbar=false/' \
        -e 's/^HistogramScopeType=.*/HistogramScopeType=0/' \
        "$art_options"
    fi
  '';
}
