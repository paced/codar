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
starting from `v2`. This repo defines a Debian base image with OpenCode and a bunch of tooling.

Tooling is defined as a list of packages to install with `apt`, `proto` (by `moonrepo`), `uv`, and
`pnpm`. `codar` will install them all first before OpenCode's daemon runs nobody needs to run
`/reload`; if the instance is connectable, it will be up-to-date with `codar`.

It will do this outside of the main image defintion. This repo defines some defaults that I use
which you may want to customise.

`codar` also asks you to provide an environment variable with your dotfiles, which it will install
and link before it installs anything else. I recommend you store your skills and plugins in there
as well.

### What if I want to use other package managers?

You would need to fork this repository and customise that to your needs. Most likely, you will only
need to update `packages.sh`. I suggest forking and publishing your own images; as of writing,
keeping the repo public will allow you to use GitHub's generous container registry limits.

Please submit an issue if you want to additively support new package managers rather than use
incompatible ones, e.g., moving from `proto` to `asdf` is probably not going to be accepted, but
adding `bun` might be if somebody actually wants that.

Remember that this is for the maintainer's use first and foremost so choices may not be suitable
for everyone. We encourage people to make harnesses bespoke in agentic development to conform to
your needs:

```txt
Fork https://github.com/paced/codar, read its README.md, and add support for...
```

### What is the versioning scheme?

Completely orthogonal to OpenCode's versioning scheme; we start from OpenCode `v2.x.x` as `v0.1.0`
and follow SemVer normally. Updates to OpenCode are always a minor update. Agents in CI perform
rolling updates based on GitHub Actions deterministically, and Renovate does the bumps to OpenCode
tooling.

This is so you can keep your clients up-to-date as often as possible. However, updating the server
from the connected frontend client should be possible too in a pinch.

### What limitations are there?

The limitations are mostly deliberate and based on personal philosophies from my experience in
software engineering around AI. However, these philosophies are likely to change given the
debates and experience we're (the industry is) having with AI agents.

#### Git

An AI agent improperly configured can pretend to be you publishing commits you don't want
associated with you. It can publish secrets or just read them if they are on disk and mounted.

However, working with Git is often very useful.

- When should the agent commit at all?

When the agent is doing work that is larger than a single commit or in an environment where
committing by hand is annoying. This includes agentic looping and spikes, or working in large
monorepos.

In cases like this, the agent should commit as the user without signing the commit. This indicates
untrusted commits that need to be turned into trusted ones before they can be merged.

- When should the agent push to the remote?

Never. The guard against the worst things that can happen to a project is that the containerised
agent should not be allowed to do it.

- How then can an agent help me push/work with swarms and so on?

We propose a two-agent on two-hosts approach. The devbox or host _is_ privileged and can do
anything, and the agent running on it can also do anything, including exfiltrating SSHkeys. However,
the agent on the host is extremely restricted; all of what it can do is allow-listed within an inch
of its life (lol) so the user can examine the minimal set of work it needs to do: committing,
pushing, rebasing and signing commits that exist on a different branch, and so on.

The agent on your host or devbox exists, also an OpenCode agent. It can be accessed over a tool
call from the container as a simple message that must be approved. If approved, the message will
open up a new project in OpenCode, and if your desktop instance is connected to the devbox/host as
well as the container, you'll see it on your sidebar as a separate conversation. There, you'll be
pinged to approve anything the host-level agent has to run.

#### Docker and Deployments

The containerised agent shouldn't have access to any thirdparty registries nor deployment info at
all. This means a stance against Railway's MCP, and probably Vercel tools, etc.

It shouldn't have access to Docker as that's either sharing a socket with its host or more complex
than rootless Podman, which it should have.

- What about cases where your agent wants to show you a throwaway project?

Yes, this should be allowed and is quite useful.

For example, if you want to make a web interface to learn a concept, make a quick web UI tool,
prototype something, and so on. This tool isn't going to need root or a shared socket to the host,
so rootless Podman is the way to go.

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

- Can you observe the Podman containers if a bunch are running?

Yes, the image by default serves a web UI using `cockpit-podman` at, by default:

```txt
https://cockpit-podman-<devbox-hostname>-<user-first-4-chrs>.dev.lan
```

- How does `codar` get the hostname and username?

It can't.

You need to specify them via an environment variable otherwise they'll default to user `codar` on
hostname `codar`, so: `https://cockpit-podman-codar-coda.dev.lan`.

#### Environmental Parity

With a host machine, a remote devbox, production, and `codar` in a container on that devbox along
with possibly staging, CI, and so on, you have a lot of machines your code can run on. This is not
that much worse with agentic sandboxes, in my opinion, than the past history of creating
environmental parity.

The solve, in my opinion, is to get your projects running on all environments natively rather than
relying on containers. This strengthens your application and it's more modern, in my opinion.

- My organisation requires we run local services as Docker containers!

In cases like this, we expect that means long-running containers that might have a file watcher to
run heavy services and UIs. Run those as usual on your devbox.

Then, if the agent is made aware of where these services are running (they'd need to be exposed so
the `codar`'s network has access to them), it can do things like issue RPC requests or run
Playwright verification against them at no real latency cost.

If you need to spin up a Docker container just to run a test, then you can either ask the host
agent to run it for you (eww) or run it with Podman. The "right" solution is to PR to your org's
repo something that lets you run tests on the host.

If that is not possible... then give me ideas in an issue, or maybe just `codar` is not for you.

- When I'm testing local work, where do I run the dev server?

I think these days, running dev servers on the actual bare metal machine is less common than either
Docker or a devbox, or incidentally what we're doing here.

Run your dev servers on `codar` as a deployed application connected to your IDE's debugging tools.
You get HTTPS, a real domain name, and you still get hot reloading and breakpoints.

I recommend you run the `dev` command (e.g., `pnpm dev`) through your IDE/editor's debugging tools
with or without AI, but this _does_ require a first-time setup and possibly additional dev
dependencies on your projects. For example, a Go repository would need `delve` so your debugger
works.

You can even ask the agent to point a request at the host to set this up for you since `.zed`,
`.vscode`, and `.idea` exist on file and can be checked in as a `.gitignore` exception.

#### OpenCode UI

Terminal access through the desktop app will be scoped within the container and therefore pretty
useless as remote access to your devbox.

Unlike the other issues, this is one that is probably actually annoying as it makes the terminal
in OpenCode unusuable as a remote terminal. The workarounds are simply to use the integrated
terminal in your IDE/editor or directly via SSH'd terminal emulators.

### What suggestions do you have for me when configuring my agentic setup?

- Don't rely on blocking agents from running commands or thinking preventing reading a file is
  going to stop them from reading `.env` files. Just don't use `.env` files at all in this era of
  software engineering, and find new ways to provide secrets to your tools/servers.
  - E.g., HTTP proxies attaching credentials to requests, so adapting your CLI tools with support
    for proxying (Go net/http gives you this for free, for example).
- Your agent should not have any rules stopping it from doing things. It should be fully autonomous
  because, let's face it, you're going to be frustrated and give it a bypass by day 2. With
  powerful models, also, you don't want to be too prescriptive; give it tools, get out of the way.
- Don't give your agent tools that you don't actually want it to use, or restrict them if you want
  them to use a subset. In the AI era, it is really easy to create a wrapper over your CLI tooling
  or internet APIs (REST, GraphQL, RPC etc.), so do that, add a rate limiter and maybe use a
  decision model or small LLM to perform independent judgement calls for your main agent's actions.

### You've mitigated risks, but are there more?

There's a shared kernel, the container can use local hardware/resources as it wishes, it can access
whatever there is on LAN unless you lock it down yourself, code it writes can execute later if
you're not reviewing it properly, it can read anything world-readable, and it can read any private
Git repositories mounted, including full history and names of committers.

Most of the time, none of these are a problem. Lock down networking on your LAN and you should be
mostly covered. Executing code later on the host can be a problem but we view this as something
solvable through asking a strong model to audit any legitimate possible issues. Still, your own
risk, blah blah blah.
