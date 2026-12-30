# HearthHelp

## Local macOS installs

Install each update at `~/Applications/HearthHelp.app`. Quit the running copy before replacing it. Once the new version is running from that path, move older or duplicate HearthHelp app bundles from prior installs and builds to the Trash. Keep release ZIPs and user settings.

## GitHub releases

Publish HearthHelp releases with `make release` and an authenticated GitHub CLI (`gh`). Push the version tag for the release commit first. The target builds and verifies the Mac ZIP, publishes the release with `gh`, and checks the uploaded ZIP checksum. Use `make release-zip` to build and verify the ZIP locally.

## Agent skills

### Issue tracker

Track issues and specs in [achvanov7/HearthHelp](https://github.com/achvanov7/HearthHelp/issues). See [docs/agents/issue-tracker.md](docs/agents/issue-tracker.md).

### Triage labels

Use the five default triage labels from Matt Pocock’s skills. See [docs/agents/triage-labels.md](docs/agents/triage-labels.md).

### Domain docs

The Mac app and Chrome extension share one glossary and one set of architecture decisions. See [docs/agents/domain.md](docs/agents/domain.md).
