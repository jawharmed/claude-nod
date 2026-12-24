# Monitored service

Claude Nod can show one more line in its panel: whether a web service of yours answers, and whether it is up to date. It's optional and off by default. A home server or a self-hosted tool is a typical use.

## Set it up

Open **Settings** > **Monitored Service**, turn it on, and fill in:

| Field | Example |
| --- | --- |
| Name | `Home server` |
| Address | `https://service.example/health` |
| Version field | `version`, or `build.version` if it is nested |
| GitHub repository | `owner/name` |

The address must return JSON for the version to be read:

```json
{ "status": "ok", "build": { "version": "1.0.7" } }
```

Without a version or a repository, the line only says whether the service answers.

## How versions are compared

Claude Nod looks for the latest stable release on GitHub, by **publication date**. This way it understands a project that changes its numbering, for example from `v2026.9.24` to `v1.0.8`: the second one is newer although its number is lower.

If your version was never published on GitHub, Claude Nod compares the numbers. If they don't follow the same scheme, it doesn't guess and only shows **Online**.

## Network use

Claude Nod checks every 3, 6, 12 or 24 hours, and when you click the round arrow. It contacts the address you entered and `api.github.com`, without an account or a cookie. These are its only network requests.

If the service is on your local network, macOS asks for permission the first time.
