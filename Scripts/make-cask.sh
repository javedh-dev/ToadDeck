#!/bin/sh
# Prints the Homebrew cask for a release. The Release workflow writes it to <owner>/homebrew-tap/Casks/toaddeck.rb.
#   Scripts/make-cask.sh <version> <zip sha256> <owner/repo> > Casks/toaddeck.rb
set -e
V=$1 SHA=$2 REPO=$3
[ -n "$V" ] && [ -n "$SHA" ] && [ -n "$REPO" ] || { echo "usage: $0 <version> <sha256> <owner/repo>" >&2; exit 1; }
cat <<EOF
cask "toaddeck" do
  version "$V"
  sha256 "$SHA"

  url "https://github.com/$REPO/releases/download/v#{version}/ToadDeck-#{version}.zip"
  name "ToadDeck"
  desc "Give your mouse's extra buttons new jobs"
  homepage "https://github.com/$REPO"

  livecheck do
    url :url
    strategy :github_latest
  end

  depends_on arch: :arm64
  depends_on macos: :sonoma

  app "ToadDeck.app"

  # ToadDeck isn't notarized (that needs a paid Apple developer account), so without this macOS
  # would block the first launch. Only this app's quarantine flag is removed.
  postflight_steps do
    run "/usr/bin/xattr", args:           ["-dr", "com.apple.quarantine", "{{appdir}}/ToadDeck.app"],
                          writable_paths: ["{{appdir}}/ToadDeck.app"]
  end

  uninstall quit: "dev.toaddeck.app"

  zap trash: [
    "~/Library/Application Support/ToadDeck",
    "~/Library/Preferences/dev.toaddeck.app.plist",
  ]
end
EOF
