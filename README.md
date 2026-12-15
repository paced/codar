# codar

> Note: As of writing, the README.md/spec isn't true, and this tool isn't ready.

Personal OpenCode image for sandboxed project-mounted web-based instances

## Getting Started

Not yet written.

## Why?

OpenCode is a great tool but the defaults are not very secure for the paranoid (like me). We want
the harness to be able to run whatever it wants but read only project files, and have no access to
privileged information.

I doubt this is the only implementation of this on the internet. I encourage you to fork or just
take the files for yourself and ask your agent to adapt to your needs.

## How does it work?

The main output is a Docker image published at this repo and a rolling `latest` and `v<major>` tag
starting from `v2`. We define a Debian base image with OpenCode and a whole lot of tooling.

Tooling is defined as a list of packages to install with `apt`, `proto` (by `moonrepo`), `uv`, and
`pnpm`. `codar` will install them all first before OpenCode's daemon runs nobody needs to run
`/reload`; if the instance is connectable, it will be up-to-date with `codar`.

It will do this outside of the main image defintion. This repo defines some defaults that I use
which you may want to customise.

`codar` also asks you to provide an environment variable with your dotfiles, which it will install
and link before it installs anything else. We recommend you store your skills and plugins in there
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

Git:

- You cannot commit if you must sign your commits, and you cannot push. There is no secure way to
  allow your agent to push code as you.
- You can only clone public repositories.

Therefore, it is important that you're connecting your IDE/editor to your dev machine/server and
not the container running on it.

Docker:

- No Docker access at all. Verifying Docker images is up to you, as is deploying them.

Diligence/Philosophies:

- Don't rely on blocking agents from running commands or thinking preventing reading a file is
  going to stop them from reading `.env` files. Just don't use `.env` files at all in this era of
  software engineering, and find new ways to provide secrets to your tools/servers.
  - E.g., HTTP proxies attaching credentials to requests, so adapting your CLI tools with support
    for proxying (Go net/http gives you this for free, for example).
- Your agent should not have any rules stopping it from doing things. It should be fully autonomous
  because, let's face it, you're going to be frustrated and give it a bypass by day 2.
- Don't give your agent tools that you don't actually want it to use, or restrict them if you want
  them to use a subset. In the AI era, it is really easy to create a wrapper over your CLI tooling
  or internet APIs (REST, GraphQL, RPC etc.), so do that, add a rate limiter and maybe use a
  decision model or small LLM to perform independent judgement calls for your main agent's actions.
