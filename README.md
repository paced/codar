# codar

Personal OpenCode image for sandboxed project-mounted web-based instances

## Getting Started

Copy the `docker-compose.yml`, edit it, and deploy it. I recommend `/srv/codar`, and copying the
block for every instance of it you need.

The generic image installs OpenCode configuration, agents, and skills at startup by linking the
dotfiles described by the mounted `.dotconfig.yaml`. Public repositories can be listed there
directly. Private repositories should be cloned on the host where credentials are available and
mounted read-only into the container, then referenced by absolute path in `.dotconfig.yaml`:

```yaml
repos:
  - https://github.com/paced/agents.git
  - /home/codar/dotfiles-repos/paced-devbox
```

For example, mount the host-cloned repositories with
`- /path/to/dotfiles-repos:/home/codar/dotfiles-repos:ro`. Absolute directory paths are linked
directly and never cloned or fetched, so no SSH keys or Git credentials are needed inside codar.

### Profile images

For a profile that should start with everything already in place, build the `profile-config` target.
Profile images bake the dotfiles, linked configuration, and software lists into the image and can
be built without Git credentials by passing host-cloned repositories as build contexts.

```sh
docker buildx build --load \
    --target profile-config \
    --build-arg PROFILE=example \
    --build-arg PROFILE_REVISION=local \
    --build-context profile-tools-input=/path/to/tools-context \
    --build-context profile-config-input=/path/to/config-context \
    -t codar-example:local .
```

The `profile-tools-input` context provides `.dotconfig.yaml` and each referenced repository's
`.config/shell/software` and `.proto/.prototools` files. The `profile-config-input` context provides
`.dotconfig.yaml` and a `repos/<name>` tree for every repository referenced by absolute path.
Repositories are copied into `/home/codar/dotfiles-repos/<name>` during the build, so linked paths
point at immutable image files. The entrypoint detects the baked marker and skips cloning, linking,
and software installation.

## Why do you even need this?

AI agents generally can be trusted with most tasks but the worst things it can do are pretty bad
and should be avoided.

- It should not be able to read your environment variables that might contain secrets, or likewise
  any files that contain secrets.
- It should not be able to permanently alter the host operating system.
  - Therefore, it should not be able to access the root Docker socket.
- It should not be able to push as you or sign your commits.
  - It therefore will not be able to fetch, pull, and so on.

### Aren't those limitations really annoying?

Maybe, but they're deliberate.

The biggest loss of capability in my view is the ability to commit, push, and generally work with
Git. When you need an agent to help with this, just use the host agent through Zed to do what you
wanted to do instead.

### Deployments

Codar also exposes an ability to perform persistent deployments over your LAN with `caddy` and
`podman`, managed by `cockpit-podman`.

I recommend that anything you use long-term uses some other kind of deployment, but this is useful
for throwaway projects, having the AI teach you something, and so on.

These deployments take the format:

```txt
https://<repo-slug>-<codar-hostname>.codar.lan
```

For example:

```txt
https://go-project-devbocks.codar.lan
```

This is up to the agent's discretion.

#### Management

By default, we serve a web UI for observing containers in `codar` using `cockpit-podman`:

```txt
https://cockpit-podman-<codar-hostname>.codar.lan
```

`codar` can't figure out the hostname so you'll need to specify it via the `HOSTNAME` envar.

#### Persistence

You'll want to create directories to be kept between instances before you mount them to the Codar
containers in the `docker-compose.yml`. They must be accessible to your user.

```sh
mkdir -p ~/.local/share/codar-<variant>/podman \
    ~/.local/share/codar-<variant>/caddy/config \
    ~/.local/share/codar-<variant>/caddy/data \
    ~/.local/share/codar-<variant>/deployments
```

Stopping a deployment requires removing its configuration entirely, otherwise it will persist
across restarts.

Deployment containers can keep generated files by bind-mounting a directory under
`/home/codar/deployments`, which maps to `${HOME}/.local/share/codar/deployments` on the host:

```sh
podman run -d --name my-app-abc1234 \
    -v /home/codar/deployments/my-app-abc1234:/data \
    -p 8080:8080 \
    my-app:latest
```

For additional host mounts, such as read-only generated inputs or a separate build output
directory, add them to `docker-compose.yml` or a `docker-compose.override.yml`:

```yaml
services:
  codar:
    volumes:
      - ${HOME}/generated:/home/codar/generated:ro
```

Paths mounted into `codar` are also available as bind-mount sources for deployment containers,
because those containers run inside `codar`'s namespace:

```sh
podman run -d --name my-app-abc1234 \
    -v /home/codar/generated:/app/generated:ro \
    -v /home/codar/deployments/my-app-abc1234:/data \
    my-app:latest
```
