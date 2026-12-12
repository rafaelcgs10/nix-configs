{ pkgs, ... }:

let
  coreutils = "${pkgs.coreutils}/bin";

  # Synology bundles an xcb-only Qt and copies Nix-patched binaries into HOME.
  #
  # The vendored launcher copies package/cloudstation (344 MB) out of the store
  # into ~/.SynologyDrive/SynologyDrive.app on first run and then execs the
  # copy. Its copier runs on a worker thread that main() does not join, so when
  # main returns first Qt aborts with "QThread: Destroyed while thread is still
  # running" (seen 2026-12-12 after the 4.0.17892 -> 4.2.1-20062 bump) and the
  # copy stops mid-file. The payload's own INFO version file is written early,
  # so every later start then believes the tree is complete: that run left 33
  # libraries absent and libQt5Core.so.5 truncated to 3.87 of 6.52 MB, whose
  # last three PT_LOAD segments sit past EOF, so ld.so took SIGBUS zeroing the
  # segment tail and every cloud-drive-ui start crashed in the loader.
  #
  # So do the copy here instead, and never let a failed one look finished:
  # stage beside the target, move into place atomically, and write the marker
  # only afterwards. A crash mid-copy leaves no marker, so the next start
  # retries rather than running a truncated payload. Because the tree we hand
  # over already carries a matching INFO, the launcher takes its
  # source_version == target_version path and its own copier never runs.
  # Keep data/ and log/; refresh only the copied payload.
  synologyDrive = pkgs.synology-drive-client.overrideAttrs (old: {
    nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.makeWrapper ];
    postFixup = (old.postFixup or "") + ''
      wrapProgram "$out/bin/synology-drive" \
        --set SYNOLOGY_NIX_PACKAGE "$out" \
        --set QT_QPA_PLATFORM xcb \
        --set QT_STYLE_OVERRIDE Fusion \
        --run '
          state_dir="$HOME/.SynologyDrive"
          app_dir="$state_dir/SynologyDrive.app"
          marker="$state_dir/.nix-package"
          payload="$SYNOLOGY_NIX_PACKAGE/opt/Synology/SynologyDrive/package/cloudstation"
          installed_package=
          if [ -r "$marker" ]; then
            # The wrapper runs under `bash -e`: an empty marker makes read
            # return 1, which would abort the launch with no diagnostic.
            IFS= read -r installed_package < "$marker" || :
          fi
          if [ "$installed_package" != "$SYNOLOGY_NIX_PACKAGE" ] \
            || [ ! -x "$app_dir/bin/cloud-drive-ui" ]; then
            staging="$state_dir/.SynologyDrive.app.staging.$$"
            ${coreutils}/mkdir -p "$state_dir"
            ${coreutils}/rm -f "$marker"
            ${coreutils}/rm -rf "$staging"
            if ${coreutils}/cp -R "$payload" "$staging"; then
              ${coreutils}/chmod -R u+w "$staging"
              ${coreutils}/rm -rf "$app_dir"
              ${coreutils}/mv "$staging" "$app_dir"
              printf "%s\n" "$SYNOLOGY_NIX_PACKAGE" > "$marker"
            else
              ${coreutils}/rm -rf "$staging"
              echo "synology-drive: could not stage the client payload into $state_dir" >&2
              exit 1
            fi
          fi
        '
    '';
  });
in
{
  home.packages = [
    # pkgs.spotify
    # pkgs.whatsapp-for-linux
    pkgs.insomnia
    pkgs.telegram-desktop
    pkgs.caprine-bin
    pkgs.obs-studio
    synologyDrive
    # unstable.lutris
    pkgs.tlaplusToolbox
    pkgs.discord
    # pkgs.bitwarden
    # (pkgs.callPackage ../iopaint/default.nix {})
    # (newer_pkgs.qt6Packages.callPackage ../gpt4all.nix {})

    # pkgs.google-cloud-sdk
  ];
}
