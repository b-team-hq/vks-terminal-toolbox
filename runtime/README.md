# The runtime

What makes a container image a VKS Terminal toolbox, as an image to copy from: the programs VKS
Terminal runs in a toolbox pod, and nothing else. It is `FROM scratch`, tagged with the toolbox's
version ([../VERSION](../VERSION)), such as `vks-terminal-runtime:0.14.0`.
[../docs/contract.md](../docs/contract.md) says what VKS Terminal expects of an image, the
runtime's part and the rest.

The [toolbox images](../image/README.md) copy it in whole, onto their operating system and CLIs. An
image on another base can do the same:

```dockerfile
COPY --from=ghcr.io/b-team-hq/vks-terminal/vks-terminal-runtime:<version> / /
```

A [release](../README.md#releases) builds, tests and publishes it. Build it yourself to change it.

## What it holds

| Path | What it is |
| --- | --- |
| `/usr/local/bin/toolbox` | `toolbox start`, a toolbox image's command, and `toolbox info` ([what it shows](../docs/toolbox.md#toolbox-info)). `/usr/local/bin/toolbox-info` is a link to it. |
| `/usr/local/bin/vks-terminal-auth` | Gives kubectl the user's identity ([../auth](../auth/README.md)) |
| `/usr/local/bin/vks-terminal-shell` | The command of every terminal connection |
| `/usr/local/bin/vks-terminal-files` | Writes the files a user uploads from the page |
| `/usr/local/bin/vks-terminal-kubeconfig` | Replaces kubectl's configuration in VKS Terminal for vCenter's pods ([what it does](../docs/toolbox.md#vks-terminal-kubeconfig)) |
| `/etc/profile.d/vks-terminal.sh` | What a login shell shows first, for an image whose `/etc/profile` reads `/etc/profile.d` |
| `/usr/local/share/vks-terminal/versions/vks-terminal-auth` | vks-terminal-auth's version, which `toolbox info` lists |
| `/usr/share/doc/vks-terminal/` | VKS Terminal's `LICENSE` and `NOTICE`, and Go's licence (`go.LICENSE`) |

Every program is a static Go binary for Linux on x86-64, so it runs on any base image. What the
programs need from the image around them (bash, kubectl, a CA bundle and so on) is in
[the contract](../docs/contract.md). An image's labels, command, user and environment do not come
with a copy: an image that copies the runtime sets them itself, as
[`../image/Containerfile`](../image/Containerfile) does.

## Before you start

| You need | For |
| --- | --- |
| podman (Linux, or a podman machine on macOS) and make | Building and testing |

## Build and test it

```bash
make                                                                    # vks-terminal-runtime:<version>
make REPOSITORY=registry.example.com/vks-terminal/vks-terminal-runtime  # tagged for a registry
make test
```

`make` first builds vks-terminal-auth from [`../auth`](../auth/README.md), as the image
`vks-terminal-auth:<version>`, and the runtime carries that build. The build checks (`gofmt`,
`go vet`, `go test`) and builds the other four programs in the Go image `../auth` pins. They use
Go's standard library only, so the build downloads nothing but that image.

`make test` ([`tests/run`](tests/run)) looks at the image from outside, since it has no shell to
test it from inside: it holds the files in [`tests/files`](tests/files) and no other, every program
runs with nothing else in the image and reports the image's version, and `toolbox start` prints the
contract's number first, the one the image's label `vks-terminal.contract` carries. Whether an
image with the runtime in it works as a toolbox is the toolbox images' test
([`../image/tests`](../image/README.md#test-the-images)).

[`tests/idle`](tests/idle) tests how `toolbox start` ends an unused pod, with the binary alone and
hours of a few seconds. It needs Linux with `unshare`, `nsenter` and dtach, as root or with user
namespaces; CI runs it on the binary of the image it built.

## Check an image

[`check-image`](check-image) checks that an image keeps [the contract](../docs/contract.md), with
podman or docker (`ENGINE=docker`), without a cluster: the image's configuration, the lines it
prints when it starts as a pod of each flavor of VKS Terminal starts it, the programs and what
they need, the CA bundle and kubectl's context that `toolbox start` leaves, a login shell and an
upload. It prints one line per check and exits 1 if one failed.

```bash
./check-image registry.example.com/tools/my-toolbox:1.0
```

The [toolbox images](../image/README.md) and the [examples](../examples/README.md) are checked
with it, and [the guide to a toolbox image of your own](../docs/build-your-own.md) says what to do
about each line it can print.

[`tests/broken-images`](tests/broken-images) tests check-image itself. From an image that keeps
the contract, it builds one image for each thing the contract asks for, without that thing, and
expects check-image to fail each of them with a line that names it; an image without what the
contract calls optional must still pass. CI runs it on the Photon OS example.

## Files

| File | What it does |
| --- | --- |
| [`check-image`](check-image) | Checks any image against the contract |
| [`Containerfile`](Containerfile) | The image, stage by stage |
| [`files/`](files/) | Files the image carries as they are: the login shell's first lines |
| [`Makefile`](Makefile) | Builds vks-terminal-auth, then the runtime; tests it |
| [`tests/`](tests/) | `run`, which tests the image, the list of its files, `idle`, and `broken-images`, which tests `check-image` |
| [`toolbox/`](toolbox/) | `toolbox`, in Go with no dependencies: `toolbox info` and `toolbox start` |
| [`vks-terminal-kubeconfig/`](vks-terminal-kubeconfig/) | `vks-terminal-kubeconfig`, in Go with no dependencies |
| [`../auth/cmd/vks-terminal-shell/`](../auth/cmd/vks-terminal-shell/main.go) | `vks-terminal-shell`, which the build checks and builds from `../auth` (the build context `auth-source`, which make passes) |
| [`../auth/cmd/vks-terminal-files/`](../auth/cmd/vks-terminal-files/main.go) | `vks-terminal-files`, checked and built as `vks-terminal-shell` is |
