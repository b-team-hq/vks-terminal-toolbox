# Example toolbox images

Toolbox images on other bases than the [default images](../image/README.md)' Ubuntu, each as
small as a toolbox can be: a base image, kubectl, and the [runtime](../runtime/README.md), which
holds the programs VKS Terminal runs in a toolbox pod. Start an image of your own from one of them.

| Example | Base |
| --- | --- |
| [`photon/`](photon/Containerfile) | Photon OS 5 |
| [`ubi/`](ubi/Containerfile) | Red Hat's Universal Base Image 9, minimal |

What makes each a toolbox is in [the contract](../docs/contract.md): the runtime copied in whole,
kubectl and bash on the `PATH`, the distribution's public CAs, and the image's own label,
environment, user and command, which a toolbox pod takes from the image. Everything else is
yours to choose.

## Build and check them

```bash
make                # every example: vks-terminal-example:photon-<version>, ...
make test           # each keeps the toolbox contract
make photon test-photon
```

`make` first builds the runtime from [`../runtime`](../runtime/README.md);
`make RUNTIME_IMAGE=...` uses one you name instead, such as a release's. `make test` runs
[`../runtime/check-image`](../runtime/check-image) on each, which you can run on your own image
in the same way. CI builds and checks the examples on every change to them or to the runtime.

## What the examples leave out

- **Tools.** There is no helm, k9s, git or jq. Each `Containerfile` says where yours go.
- **dtach.** Neither base offers it in its own packages. Without it a user's shell ends with its
  terminal connection; with it on the `PATH` the shell stays, and the page returns to it.
- **The user's name, in `ubi/`.** A toolbox pod runs as user 1000, and nothing in the runtime
  needs a line for it in `/etc/passwd`; `photon/` adds one, so that the prompt has a name to show.
