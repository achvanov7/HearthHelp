# HearthHelp

## Local macOS installs

Install each update at `~/Applications/HearthHelp.app`. Quit the running copy before replacing it. Once the new version is running from that path, move older or duplicate HearthHelp app bundles from prior installs and builds to the Trash. Keep release ZIPs and user settings.

## GitHub releases

Publish HearthHelp releases from the terminal with the authenticated GitHub CLI (`gh`). Push the version tag first, then run `gh release create <tag> <Mac ZIP> --repo achvanov7/HearthHelp --verify-tag --notes-file <release notes>`. Verify the published release and its ZIP attachment with `gh release view <tag> --repo achvanov7/HearthHelp`.

## Agent skills

### Issue tracker

Track issues and specs in [achvanov7/HearthHelp](https://github.com/achvanov7/HearthHelp/issues). See [docs/agents/issue-tracker.md](docs/agents/issue-tracker.md).

### Triage labels

Use the five default triage labels from Matt Pocock’s skills. See [docs/agents/triage-labels.md](docs/agents/triage-labels.md).

### Domain docs

The Mac app and Chrome extension share one glossary and one set of architecture decisions. See [docs/agents/domain.md](docs/agents/domain.md).
