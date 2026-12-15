# codar

> Note: As of writing, the README.md/spec isn't true, and this tool isn't ready.

Personal OpenCode image for sandboxed project-mounted web-based instances

## Getting Started

Not yet written.

## Why?

OpenCode is a great tool but the defaults are not very secure for the paranoid (like me). I want
the harness to be able to run whatever it wants but access only project files, and have no access to
privileged information.

I doubt this is the only implementation of this on the internet. I encourage you to fork or just
take the files for yourself and ask your agent to adapt to your needs.

## How does it work?

The main output is a Docker image published at this repo and a rolling `latest` and `v<major>` tag
starting from `v2`. This repo defines a Debian base image with OpenCode plus default tooling.

Tooling is defined as a list of packages to install with `apt`, `proto` (by `moonrepo`), `uv`, and
`pnpm`. `codar` will install them all first before OpenCode's daemon runs. It reads these from your
dotfiles: `codar` takes a read-only volume of some of your dotfiles, overwrites them in the
container on run, and then installs packages from `.config/shell/software/` (see my
[dotfiles](https://github.com/paced/dotfiles) for how this needs to look).

As a result, each time you recreate `codar`, when OpenCode is available from it, it will be fully
synced and up to date with all your configurations!

Additionally, this repo introduces the idea of an optional "bridge" between the `codar` container
and the devbox/host's OpenCode; the only difference is that bridge commands and the bridge
agents themselves need far more permissions and cannot run autonomously.

### What is the versioning scheme?

We start from OpenCode `v2.x.x` as `v0.1.0` and follow SemVer normally. Updates to OpenCode are
always a minor update. Agents in CI perform rolling updates based on GitHub Actions
deterministically, and Renovate does the bumps to OpenCode tooling.

### What limitations are there?

- Git commits cannot be signed, and pushing is not possible without calling the bridge.
  - If you need to push and sign/change the author of commits made by the agent, call the bridge
    to do this. However, it might be best whenever possible to do commits on the host yourself.
- There is no Docker; instead a rootless Podman and a `cockpit-podman` default deployment.
- Parity is marginally more difficult between your app/services.
  - Recommendation is: connect to IDE on devbox and run/debug there too. Let agent access the
    running service if necessary via the LAN, but it can run its own containerised version of the
    service if needed.
- The terminal in OpenCode becomes far less useful.

### Deployments

`codar` can do personal deployments on your LAN.

For example, if you want to make a web interface to learn a concept, make a quick web UI tool,
prototype something, and so on, `codar` can use Podman to serve a containerised web app.

The agent can also modify a Caddy configuration to serve whatever HTTPS-terminated traffic it wants
on a wildcard domain configured at your router/a DNS server you control. If you have set up your
VLAN correctly, only you on the LAN can access these, the agent deploys at whatever name it wants,
and they're created on-the-fly rather than prepared beforehand.

These deployments take the format:

```txt
https://<random-alphanum-7ch-string>.<repo-slug>.<devbox-hostname>-<user-first-4-chrs>.dev.lan
```

For me, that might be:

```txt
https://asdf123.go-project.devbocks-pace.dev.lan
```

By default, we serve a web UI for observing containers in `codar` using `cockpit-podman`:

```txt
https://cockpit-podman-<devbox-hostname>-<user-first-4-chrs>.dev.lan
```

`codar` can't figure out the hostname nor username so you need to specify them via `HOSTNAME` and
`USERNAME` envars.
