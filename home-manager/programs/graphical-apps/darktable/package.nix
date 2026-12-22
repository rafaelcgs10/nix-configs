# darktable built from upstream master, with two local patches:
#   darktable-headless-xmp-sync.patch  `--sync-xmp`: reconcile updated XMP
#                                      sidecars into library.db without the GUI
#                                      (dt-sync and the darktable-xmp-sync timer)
#   darktable-dcp-support.patch        Adobe DNG camera profiles (.dcp) in the
#                                      input color profile module, see below
#
# Bumps are manual only: no auto-update lane moves this build. The base is
# nixpkgs-darktable (pinned to a fixed rev in flake.nix) so a nixpkgs bump never
# forces a rebuild either. To bump master:
#   git ls-remote https://github.com/darktable-org/darktable refs/heads/master
# then update rev, hash and version together, and check that both patches still
# apply (they are regenerated from a rebased branch, not hand-edited).
#
# DCP support. A .dcp in ~/.config/darktable/color/dcp/ shows up as an input
# profile ("Camera Model: Profile Name"). It renders through upstream's own DNG
# look engine (colorin.c _process_dng_look, as for DNGs with an embedded
# profile): the ForwardMatrix is blended for the as-shot white and normalised to
# D50, then the HueSatMap runs and, unlike upstream for DNGs, the LookTable as
# well, on CPU and OpenCL. The profile's tone curve is not applied, so
# sigmoid/agx keep owning tone. When color calibration adapts, the patch hands
# it the illuminant cast in exactly the form it will remove, so the pair
# cancels and color calibration stays in charge of creative white balance.
#
# Only the src/external/* submodules are fetched. darktable also registers
# src/tests/integration (darktable-tests, ~900MB of raw test images), which the
# build never reads. Pulling it trips GitHub's per-IP rate limit for anonymous
# git, and GitHub answers the *next* request (LibRaw's) with HTTP 401, which
# shows up as "could not read Username for 'https://github.com'".
# gitConfigFile is exported as GIT_CONFIG_GLOBAL for every git call in the
# fetch, and `git submodule update --init` with no paths only initialises
# submodules matched by submodule.active.
{
  lib,
  darktable,
  fetchFromGitHub,
  libarchive,
  # darktable's ONNX-based AI features (denoise, upscale, object masks). The
  # models are linked in by home-manager, see ai-models.nix.
  withAi ? true,
}:

(darktable.override { inherit withAi; }).overrideAttrs (old: {
  pname = "darktable";
  # tracks master, not a tag: the date keeps the store path honest
  version = "5.8.0-unstable-2026-12-19";

  src = fetchFromGitHub {
    owner = "darktable-org";
    repo = "darktable";
    rev = "cae8e5de576d1a265928bc69961c61ce8eeed759";
    fetchSubmodules = true;
    gitConfigFile = builtins.toFile "darktable-submodules.gitconfig" ''
      [submodule]
      	active = src/external/*
    '';
    hash = "sha256-US1M2OzM3jw8C1XrOegong0dvDMKGAFxRABG2f6zbH8=";
  };

  patches = (old.patches or [ ]) ++ [
    ./darktable-headless-xmp-sync.patch
    ./darktable-dcp-support.patch
  ];

  # master requires libarchive even without the AI features
  buildInputs = (old.buildInputs or [ ]) ++ [ libarchive ];

  # fetchFromGitHub strips .git, so `git describe` would report
  # "unknown-version"; CMakeLists takes PROJECT_VERSION instead
  cmakeFlags = (old.cmakeFlags or [ ]) ++ [ "-DPROJECT_VERSION=5.8.0" ];

  # the base derivation greps `darktable --version` for the nix version string,
  # which the datestamped version never matches
  doInstallCheck = false;

  meta = (old.meta or { }) // {
    description = "darktable (master snapshot) with headless XMP sync and DCP input profiles";
    mainProgram = "darktable";
  };
})
