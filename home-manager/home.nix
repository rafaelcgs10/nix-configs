{ config, pkgs, pkgsUnstable, lib, getBin, osConfig ? null, ... }:

let
  hostName = if osConfig == null then "" else osConfig.networking.hostName or "";
  isBbtablet = hostName == "bbtablet";
  isWsl = hostName == "wsl";
in {
  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;

  # Stylix: system-wide Catppuccin Mocha (base16) theming. It auto-themes
  # neovim, fzf, tmux, gtk, qt, btop, bat and more. Starship keeps its
  # hand-built Catppuccin powerline; Doom Emacs, the KDE desktop and Ghostty
  # use Catppuccin's own themes, which switch Latte/Mocha by day/night
  # (programs/kde, doom config.el). Stylix itself has one scheme only.
  stylix = {
    enable = true;
    polarity = "dark";
    base16Scheme = "${pkgs.base16-schemes}/share/themes/catppuccin-mocha.yaml";
    # App theming needs no real wallpaper; use a solid base00 pixel.
    image = config.lib.stylix.pixel "base00";
    # Keep the Nerd Font so terminal/powerline glyphs render.
    fonts.monospace = {
      package = pkgs.nerd-fonts.hack;
      name = "Hack Nerd Font Mono";
    };
    targets.starship.enable = false;  # keep the hand-built powerline preset
    targets.librewolf.profileNames = [ "default" ];  # theme the managed profile
    # gtksourceview theming works via an overlay that changes the package hash,
    # which forces Inkscape (and anything else depending on gtksourceview) to
    # compile from source on every nixpkgs bump instead of using the binary
    # cache. Cosmetic loss is tiny (source-view widget colors); build cost huge.
    targets.gtksourceview.enable = false;
  };

  # opencode is a custom package (not programs.opencode), so Stylix can't theme
  # it; point it at its built-in catppuccin theme directly.
  xdg.configFile."opencode/opencode.json".text = builtins.toJSON {
    "$schema" = "https://opencode.ai/config.json";
    theme = "catppuccin";
  };

  # These programs are enabled so Stylix themes them:
  gtk = {
    enable = true;               # stylix.targets.gtk (adw-gtk3 widget colours)
    iconTheme = {                # Stylix doesn't set an icon theme; use Papirus
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
  };
  qt.enable = true;               # stylix.targets.qt (Qt5/Qt6 apps)
  programs.tmux.enable = true;    # stylix.targets.tmux
  programs.delta = {              # git diffs (Stylix has no delta target)
    enable = true;
    enableGitIntegration = true;
    # Catppuccin Mocha added/removed line backgrounds (catppuccin/delta).
    options = {
      minus-style = "normal \"#53394c\"";
      minus-emph-style = "normal \"#694559\"";
      plus-style = "normal \"#394545\"";
      plus-emph-style = "normal \"#4e6356\"";
    };
  };

  # Expire old home-manager generations weekly so they don't pin
  # years of closures in the nix store as GC roots.
  services.home-manager.autoExpire = {
    enable = true;
    frequency = "weekly";
    timestamp = "-30 days";
  };

  # User-level GC: the system nix.gc runs as root and never touches
  # ~/.local/state/nix/profiles (nix profile + home-manager generations),
  # so those accumulate as GC roots without this.
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  programs.ssh = {
    enable = true;
    enableDefaultConfig = false;

    settings = {
      "*" = {
        ForwardAgent = false;
        AddKeysToAgent = "no";
        Compression = false;
        ServerAliveInterval = 0;
        ServerAliveCountMax = 3;
        HashKnownHosts = false;
        UserKnownHostsFile = "~/.ssh/known_hosts";
        ControlMaster = "no";
        ControlPath = "~/.ssh/master-%r@%n:%p";
        ControlPersist = "no";
      };

      "orangessh.rafaelcgs.com" = {
        HostName = "orangessh.rafaelcgs.com";
        User = "rafael";
        ProxyCommand = "${pkgs.cloudflared}/bin/cloudflared access ssh --hostname %h";
      };
    };
  };

  home.stateVersion = "26.05";

  home.username = "rafael";
  home.homeDirectory = "/home/rafael";

  home.sessionVariables = {
    XDG_DATA_DIRS="${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}:${pkgs.gtk3}/share/gsettings-schemas/${pkgs.gtk3.name}:$XDG_DATA_DIRS";
    # Prevent Java/Swing apps (like jEdit) from being double-scaled on Wayland/XWayland.
    _JAVA_OPTIONS = "-Dawt.useSystemAAFontSettings=on -Dsun.java2d.uiScale=1";
    JAVA_OPTS = "-Xverify:none";
    PAGER = "less";
    GTK_USE_PORTAL = "1";
    EDITOR = "vim";
    # LSP_USE_PLISTS = "true";

    # Wayland native rendering for Qt/GTK apps (performance at 4K scaling).
    # Note: do NOT set GDK_BACKEND here. xdg-desktop-portal-gnome 50+ treats
    # *any* explicit GDK_BACKEND as "forced" and refuses to expose dialog
    # interfaces (Access, Camera, FileChooser, …), which breaks portal-using
    # apps like GNOME Snapshot, Firefox getUserMedia, etc. GTK4 already picks
    # Wayland automatically when WAYLAND_DISPLAY is set.
    QT_QPA_PLATFORM = "wayland;xcb";
    SDL_VIDEODRIVER = "wayland";
    CLUTTER_BACKEND = "wayland";
    MOZ_ENABLE_WAYLAND = "1";
    NIXOS_OZONE_WL = "1";
    ELECTRON_OZONE_PLATFORM_HINT = "auto";
    # Improve XWayland app rendering (apps that can't use Wayland)
    XCURSOR_SIZE = "32";

    USER_HOME = "/home/rafael";
    DIRENV_ALLOW_NIX = 1;
    CVC5_SOLVER = "/nix/store/wn18dx41k7b81naxgb3bv3qmkllaprsc-home-manager-path/bin/cvc5";
    IPROVER_HOME = "~/.nix-profile/bin";
    SATALLAX_HOME = "~/.nix-profile/bin";
    LEO3_HOME = "~/.nix-profile/bin";
    IQ_AUTH_TOKEN = "MY_TOKEN";
  } // lib.optionalAttrs isBbtablet {
    # Only the tablet needs this IPU3 camera bridge. Do not preload it into
    # desktop compositors such as COSMIC on bbstation.
    LD_PRELOAD = "${pkgs.pipewire}/lib/pipewire-0.3/v4l2/libpw-v4l2.so";
  };

  home.file.".config/winapps/compose.yaml".text = builtins.readFile ../winapps/compose.yaml;

  xdg.configFile."winapps/winapps.conf".text = ''
    RDP_USER="MyWindowsUser"
    RDP_PASS="MyWindowsPassword"
    RDP_DOMAIN=""
    RDP_IP="127.0.0.1"
    RDP_PORT="3389"
    VM_NAME="RDPWindows"
    WAFLAVOR="docker"
    # FreeRDP /scale: Windows renders its UI at this DPI (100, 140 or 180 only).
    # 140 looked oversized on the 2.0-scaled COSMIC outputs; 100 fits.
    RDP_SCALE="100"
    REMOVABLE_MEDIA="/run/media"
    # /dynamic-resolution: the Windows desktop follows the window size instead
    # of a fixed resolution.
    RDP_FLAGS="/cert:ignore /sound /microphone +home-drive /network:lan /gfx /dynamic-resolution"
    DEBUG="false"
    AUTOPAUSE="off"
    AUTOPAUSE_TIME="300"
    FREERDP_COMMAND="xfreerdp"
    PORT_TIMEOUT="5"
    RDP_TIMEOUT="30"
    APP_SCAN_TIMEOUT="60"
    BOOT_TIMEOUT="120"
    HIDEF="on"
  '';

  home.activation.fixWinAppsDesktopEntries = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    app_dir="${config.home.homeDirectory}/.local/share/applications"
    if [ -d "$app_dir" ]; then
      for desktop_file in "$app_dir"/*.desktop; do
        if [ -e "$desktop_file" ] && ${pkgs.gnugrep}/bin/grep -q 'Exec=/nix/store/.*/bin/winapps' "$desktop_file"; then
          ${pkgs.gnused}/bin/sed -i \
            's#Exec=/nix/store/[^ ]*/bin/winapps#Exec=/run/current-system/sw/bin/winapps#' \
            "$desktop_file"
        fi
      done
    fi
  '';

  xdg = {
    enable = true;
    mime.enable = true;
    mimeApps = {
      enable = true;
      defaultApplications = {
        # "application/pdf" = [ "org.gnome.Evince.desktop" ];
        # "image/jpeg" = [ "org.gnome.eog.desktop" ];
        # "x-scheme-handler/http=" = [ "brave-browser.desktop" ];
        # "x-scheme-handler/https=" = [ "brave-browser.desktop" ];
        # "x-scheme-handler/chrome" = [ "brave-browser.desktop" ];
        # "text/html" = [ "brave-browser.desktop" ];
        # "application/x-zip" = [ "org.gnome.FileRoller.desktop" ];
        # "application/zip" = "org.gnome.FileRoller.desktop";
        # "application/rar" = "org.gnome.FileRoller.desktop";
        # "application/7z" = "org.gnome.FileRoller.desktop";
        # "application/*tar" = "org.gnome.FileRoller.desktop";
      };
    };
  };

  # Core CLI tools, spell-check and fonts: every host gets these, including the
  # NixOS-WSL guest inside the WinApps VM (see profiles/wsl.nix).
  home.packages = [
    pkgs.gawk
    pkgs.jq
    pkgs.tree
    pkgs.ranger
    pkgs.unzip
    pkgs.unrar
    pkgs.p7zip
    pkgs.zip
    pkgs.zsh
    pkgs.dig
    pkgs.fastfetch
    pkgs.bc
    pkgs.pv
    pkgs.git-lfs
    pkgs.lazygit
    pkgs.direnv
    (pkgs.aspellWithDicts (d: [d.en d.pt_BR]))
    pkgs.hunspell
    pkgs.hunspellDicts.en_US-large
    pkgs.progress
    pkgs.netcat-gnu
    pkgs.traceroute
    pkgs.fd
    pkgs.zstd
    pkgs.sqlite
    pkgs.ripgrep
    pkgsUnstable.claude-code
    pkgs.noto-fonts
    pkgs.liberation_ttf
    pkgs.fira-code
    pkgs.emacs-all-the-icons-fonts
  ]
  # Everything else is tooling for the physical machines (networking, k8s,
  # media, wifi auditing, desktop helpers...). Skipped on WSL, where disk is
  # scarce: this block alone is ~15 GiB of closure (whisper 3 GiB, ffmpeg,
  # wifite2, veracrypt, ltex-ls, languagetool ~1 GiB each).
  ++ lib.optionals (!isWsl) [
    pkgs.nmap
    pkgs.lazydocker
    pkgs.libgccjit
    pkgs.owofetch
    pkgs.inxi
    pkgs.e2fsprogs
    pkgs.pciutils
    pkgs.openfortivpn
    pkgs.lm_sensors
    pkgs.s-tui
    pkgs.stress
    pkgs.flamegraph
    # pkgs.perf-tools
    pkgs.kubectl
    pkgs.kubernetes
    pkgs.podman
    pkgs.k9s
    pkgs.xclip
    pkgs.languagetool
    pkgs.ltex-ls-plus  # ltex-ls was archived upstream (removed in 26.11)
    pkgs.ffmpeg
    # pkgs.whisper-ctranslate2
    pkgs.gcalcli
    pkgs.conky
    pkgs.dmidecode
    pkgs.sysstat
    pkgs.hdparm
    pkgs.wdisplays
    pkgs.kanshi
    pkgs.imagemagick
    pkgs.android-tools
    # (pkgs.ripgrep.override { withPCRE2 = true; })
    pkgsUnstable.rclone
    pkgs.veracrypt
    pkgs.graphviz
    pkgs.hcxdumptool
    pkgs.hcxtools
    pkgs.hashcat
    pkgs.hashcat-utils
    pkgs.wifite2
    pkgs.iw
    pkgs.macchanger
    pkgs.aircrack-ng
    pkgs.john
    pkgs.bully
    # Deliberately stable, not unstable: gallery-dl propagates yt-dlp, and on
    # unstable that resolves against python 3.14 / curl-cffi 0.15.0, whose test
    # suite is stale and fails the build (taking the whole home-manager
    # generation with it). Stable is python 3.13 / curl-cffi 0.14.0, and using
    # it also drops a second, redundant copy of yt-dlp from the closure.
    pkgs.gallery-dl
    # pkgs.youtube-dl
    pkgs.fuse
    pkgs.sshfs
    pkgs.syncthing
    (pkgs.stdenv.mkDerivation {
      pname = "opencode-baseline";
      version = "1.17.6";
      src = pkgs.fetchzip {
        url = "https://github.com/anomalyco/opencode/releases/download/v1.17.6/opencode-linux-x64-baseline.tar.gz";
        hash = "sha256-Q3Y7b29AVyx6RVtxDApTAIeHme8NnAsSLM/3I2Qhtbs=";
        stripRoot = false;
      };
      nativeBuildInputs = [ pkgs.patchelf ];
      dontConfigure = true;
      dontBuild = true;
      dontStrip = true;
      dontPatchELF = true;
      installPhase = ''
        runHook preInstall
        install -Dm755 opencode $out/bin/opencode
        patchelf --set-interpreter "$(cat $NIX_CC/nix-support/dynamic-linker)" $out/bin/opencode
        runHook postInstall
      '';
      meta.mainProgram = "opencode";
    })
    # pkgs.gnome.file-roller
    # pkgs.gnome.eog

    # Fonts
    # pkgs.noto-fonts-cjk
    # pkgs.noto-fonts-emoji
    pkgs.dina-font
    pkgs.mononoki
    # pkgs.font-awesome_4
    # pkgs.font-awesome_5
    # (Papirus icons installed via gtk.iconTheme.package below.)
    pkgs.corefonts
    # pkgs.vistafonts
    # pkgs.wine64
    # pkgs.wineWow64Packages.full
    # pkgs.wineWowPackages.stable
    pkgs.phockup
    # (pkgs.callPackage ./spotube.nix {})
    pkgs.iosevka
    # Doom's Emacs packages are provided by nix-doom-emacs-unstraightened.
    # Nerd Font (Hack) is installed system-wide via fonts.packages in
    # nixos/configuration.nix and set as the default monospace there.

  ];

  home.enableNixpkgsReleaseCheck = false;
  # programs.firejail = {
  #   wrappedBinaries = {
  #     firefox = {
  #       executable = "${pkgs.firefox}/bin/firefox";
  #       profile = "${pkgs.firejail}/etc/firejail/firefox.profile";
  #       # desktop = "''${pkgs.firefox}/share/applications/firefox.desktop";
  #       # extraArgs = [ "--private" ];
  #     };
  #     brave = {
  #       executable = "${pkgs.lib.getBin pkgs.brave}/bin/brave";
  #       profile = "${pkgs.firejail}/etc/firejail/brave.profile";
  #     };
  #   };
  # };

  programs.fzf = {
    enable = true;
  };

  fonts.fontconfig.enable = true;

  programs.git = {
    enable = true;
    settings.user = {
      name = "rafaelcgs10";
      email = "rafaelcgs10@gmail.com";
    };
  };

  home.file.".languagetool.cfg".text = ''
    #LanguageTool configuration (5.9/2022-09-28 14:38:38 +0000)
    #Mon Apr 03 14:44:01 CEST 2023
    ltVersion=5.9
    #Profile: Default
    #Mon Apr 03 14:44:01 CEST 2023
    enabledRules.en-US=HASH_SYMBOL,E_PRIME_LOOSE,WIKIPEDIA_CONTRACTIONS,WIKIPEDIA_CURRENTLY,E_PRIME_STRICT,READABILITY_RULE_SIMPLE,READABILITY_RULE_DIFFICULT,WIKIPEDIA_12_PM,WIKIPEDIA_12_AM
    serverMode=false
    taggerShowsDisambigLog=false
    font.size=13
    useGUIConfig=false
    font.name=mononoki
    language=en-US
    serverPort=8081
    autoDetect=false
    lookAndFeelName=GTK+
    enabledCategories.en-US=Creative Writing,Text Analysis,Wikipedia
    font.style=0
  '';

  # services.lorri.enable = true;
  programs.direnv.enable = true;
  programs.direnv.nix-direnv.enable = true;
}
