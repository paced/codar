# codar

Personal OpenCode image for sandboxed project-mounted web-based instances

## Getting Started

You just need to deploy the published image. The recommended way to do this is via Dockhand.

### Configuration

- Configure the `docker-compose.yml`'s bind mounts to match the projects you want to mount.
- Set `PUID` and `PGID` to your devbox UID/GID (both default to `1000`). The container starts as
  root to install dependencies, then drops to this user before running OpenCode, so files written
  in bind mounts remain owned by your devbox user.
- Mount a read-only subset of your skills and OpenCode configuration to the container.
  - Do the same for any other configuration you want to mount.
  - Special case: mount `~/.proto/.prototools` read-only at `/home/codar/.proto/.prototools` and
    `~/.config/shell/software` at `/home/codar/.config/shell/software` as in
    [my dotfiles repo](https://github.com/paced/dotfiles) to install these dependencies before
    OpenCode's daemon runs: `apt`, `proto` (by `moonrepo`), `go`, `uv`, and `pnpm`.

## Explanation

### So, how about privileged work that can't be done in containers?

`codar` automatically installs a skill that creates a handoff artefact/text that you can give to a
host agent (a non-`codar` OpenCode instance or Zed agent) that _can_ perform the privileged work.

A Zed agent is preferable; it already has great defaults, is fast, and you'd rarely need to work
with it versus justifying setting up OpenCode on the host. If you don't use Zed, try the built-in
agent for your editor for just this purpose.

### What is the versioning scheme?

We start from OpenCode `v2.x.x` as `v0.1.0` and follow SemVer normally. Updates to OpenCode are
always a minor update. Agents in CI perform rolling updates based on GitHub Actions
deterministically, and Renovate does the bumps to OpenCode tooling.

### What limitations are there?

- Git commits cannot be signed, and pushing is not possible.
  - If you need to push and sign/change the author of commits made by the agent, you'll need to do
    a handover to the host agent.
- There is no Docker; instead a rootless Podman and a `cockpit-podman` default deployment.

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
