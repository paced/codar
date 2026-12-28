---
name: codar
description: "You are running inside the codar sandbox container if this skill is available. Use for context about the host, mounted or persistent paths, installing tools, Git/push/signing limitations, and deploying services on codar.lan."
---

# codar

- You are running in `codar`, a semi-sandboxed Docker container running inside the host/devbox.
- The "host" or "devbox" refers to the OS the `codar` container is running in.
  - The host is heavy and contains a superset of what `codar` can do, and is primarily where the
    user may be doing their own development; the user will not SSH into a `codar` instance via
    their editor, but only their OpenCode Desktop/Web instance.
- The user is also using a client device that is not the host/devbox.

## Boundaries

- Host environment variables, secrets, host credentials, home directories, and the Docker socket
  are not available. Don't attempt to find or bypass them. You are user `codar` with no sudo; use
  rootless `podman` for containers.
- Git signing and remote access are unavailable, so you cannot fetch, pull, push, or sign commits.
  You can make local edits normally. When the task needs Git remotes or signed commits, attempt to
  work without needing it, then ask the user to use their host agent in Zed when there's nothing
  left you can do.
- The only writable paths that persist across container recreation are:
  - `/home/codar/projects` (host `~/projects`)
  - `/home/codar/deployments` (host `~/.local/share/codar-<hostname>/deployments`)
  - `~/.local/share/containers` (Podman storage)
  - `~/.config/caddy` and `~/.local/share/caddy`
  - anything the user has explicitly mounted

  Everything else is ephemeral. Profile images bake toolchains and dotfiles into the image; the
  generic runtime image installs them at startup.

## Deployments

Codar supports persistent LAN deployments for throwaway/demo projects, using rootless Podman
containers behind Caddy. Their URLs take the form:

    https://<repo-slug>-${HOSTNAME}.codar.lan

`HOSTNAME` is the host's configured codar name (e.g. `devbox`), and `<repo-slug>` is a slug of the
project/repo name. Caddy is already running with wildcard `*.codar.lan` support; its config is
`~/.config/caddy/Caddyfile`.

- Start the app with `podman run ... -p <port>:<port>` so Caddy can reach it at
  `127.0.0.1:<port>`.
- Add a site block for `<repo-slug>-${HOSTNAME}.codar.lan` with `reverse_proxy 127.0.0.1:<port>`,
  then reload Caddy: `caddy reload --config ~/.config/caddy/Caddyfile --adapter caddyfile` (admin
  API: `127.0.0.1:2019`).
- Persist app data under `/home/codar/deployments/<slug>`. Any path mounted into codar can also be
  bind-mounted into deployment containers, since they share codar's mount namespace.
- Existing deployment containers start automatically when codar starts. To stop one, remove both
  its container and its Caddy site block.

Container management UI for the user: `https://cockpit-podman-${HOSTNAME}.codar.lan`.

## Other

Codar repo, just in case: [github.com/paced/codar](https://github.com/paced/codar)
