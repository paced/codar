# codar

Personal OpenCode image for sandboxed project-mounted web-based instances

## Why do you even need this?

AI agents generally can be trusted with most tasks but the worst things it can do are pretty bad
and should be avoided.

- It should not be able to read your environment variables that might contain secrets, or likewise
  anything on file that contains secrets.
- It should not be able to permanently alter the host operating system.
  - Thereofre, it should not be able to access the root Docker socket.
- It shouldn't be able to associate different personas together into a single identity.
  - Therefore, you should be able to spin up one of these for each "profile" you want to keep
    separate.
- It should not be able to push as you, or indeed do any kind of Git action with the remote.

### Aren't those limitations really annoying?

We must remain diligent and responsible as software engineers, even when building throwaway projects
that do not need as much scrutiny as our larger ones.

The biggest loss of capability is the ability to commit, push, and generally work with Git given
remotes. When you need an AI to help with this, just use a devbox AI agent through Zed to do what
you wanted to do instead, approving all of its requests as-needed.

Codar also exposes an ability to perform ephemeral deployments over your LAN with `caddy` and
`podman`, managed by `cockpit-podman`. More on this [below in Deployments](#deployments).

## How does this work?

> These are instructions to the AI agent when building this repo.

- Start with a working Debian container with `projects` mounted along with a root CA and a
  [`dotfiles`](https://github.com/paced/dotfiles) `.dotconfig.yaml`/
- Install backports to ensure openssh-server can support post-quantum SSHkeys (10.6p2).

```sh
echo "deb http://deb.debian.org/debian trixie-backports main" | \
    sudo tee /etc/apt/sources.list.d/backports.list
sudo apt update
sudo apt install -ty trixie-backports openssh-server openssh-client
```

- Modify how to SSH in - no root, no passworded SSH, SSH through port 5022.
- Install unattended-upgrades.
- Install `podman`, `cockpit-podman`, and `caddy`.
  - LAN `codar.lan` should go to the cockpit-podman instance.
  - `*.codar.lan` is already set up.
- Run the usual install instructions for the base `dotfiles` given the `.dotconfig.yaml` provided
  as mounted. This might require some special tuning for Proto.
- Install and start OpenCode's daemon now that the config and skills are probably there.
- This whole thing gets uploaded to Forgejo Packages.

This may be incomplete, but for now, it works.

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
https://<repo-slug>-<random-alphanum-7ch-string>-<codar-hostname>.codar.lan
```

For me, that might be:

```txt
https://go-project-asdf123-devbocks.codar.lan
```

By default, we serve a web UI for observing containers in `codar` using `cockpit-podman`:

```txt
https://cockpit-podman-<codar-hostname>.codar.lan
```

`codar` can't figure out the hostname nor username so you need to specify them via `HOSTNAME` and
`USERNAME` envars.
