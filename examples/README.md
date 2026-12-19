# Example toolbox images

Toolbox images to start one of your own from.
[The guide](../docs/build-your-own.md) says which to take, what to change and how to install
VKS Terminal with the result.

| Example | What it is |
| --- | --- |
| [`default/`](default/Containerfile) | A [default image](../image/README.md) with one more tool |
| [`photon/`](photon/Containerfile) | Photon OS 5, kubectl and the runtime |
| [`ubi/`](ubi/Containerfile) | Red Hat's Universal Base Image 9 (minimal), kubectl and the runtime |

`photon/` and `ubi/` are each as small as a toolbox can be: a base image, kubectl, and the
[runtime](../runtime/README.md), which holds the programs VKS Terminal runs in a toolbox pod. What
makes each a toolbox is in [the contract](../docs/contract.md): the runtime copied in whole,
kubectl and bash on the `PATH`, the distribution's public CAs, and the image's own label,
environment, user and command, which a toolbox pod takes from the image. Everything else is
yours to choose. `default/` has all of that from the image it starts from.

## Build and check them

```bash
make                # photon and ubi: vks-terminal-example:photon-<version>, ...
make test           # each keeps the toolbox contract
make photon test-photon
make default test-default DEFAULT_IMAGE=vks-terminal:1.36-<version>   # on an image make -C ../image built
```

`make` first builds the runtime from [`../runtime`](../runtime/README.md);
`make RUNTIME_IMAGE=...` uses one you name instead, such as a release's. `make test` runs
[`../runtime/check-image`](../runtime/check-image) on each, which you can run on your own image
in the same way. `make default` starts from the default toolbox image you name, or from the
release its `Containerfile` names. CI builds and checks the examples on every change to them, to
the runtime or, for `default/`, to the default images.

## What `photon/` and `ubi/` leave out

- **Tools.** There is no helm, k9s, git or jq. Each `Containerfile` says where yours go.
- **dtach.** Neither base offers it in its own packages. Without it a user's shell ends with its
  terminal connection; with it on the `PATH` the shell stays, and the page returns to it.
