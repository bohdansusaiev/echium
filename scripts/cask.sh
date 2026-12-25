#!/bin/bash
#
# Prints Fonola's Homebrew cask for one release, from its two disk images: release.yml attaches it to the release as
# fonola.rb, and the tap (bohdansusaiev/homebrew-tap) copies it from there.
# Usage: scripts/cask.sh <version> <apple-silicon.dmg> <intel.dmg>
#
set -euo pipefail
[ $# = 3 ] || { sed -n '3,6p' "$0" >&2; exit 1; }
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
ARM="$(sha "$2")"
INTEL="$(sha "$3")"

cat <<CASK
cask "fonola" do
  arch arm: "apple-silicon", intel: "intel"

  version "$1"
  sha256 arm:   "$ARM",
         intel: "$INTEL"

  url "https://github.com/bohdansusaiev/fonola/releases/download/v#{version}/fonola-v#{version}-#{arch}.dmg"
  name "Fonola"
  desc "Native YouTube Music client"
  homepage "https://github.com/bohdansusaiev/fonola"

  auto_updates true
  depends_on macos: :sequoia

  app "Fonola.app"

  # Apple hasn't notarized Fonola, so macOS would refuse to open it. The checksums above say it's the release's own.
  postflight_steps do
    run "/usr/bin/xattr", args: ["-dr", "com.apple.quarantine", "{{appdir}}/Fonola.app"], sudo: false
  end

  zap trash: [
    "~/Library/Application Support/Echium",
    "~/Library/Containers/io.github.bohdansusaiev.echium",
    "~/Library/Containers/io.github.bohdansusaiev.echium.widgets",
  ]
end
CASK
