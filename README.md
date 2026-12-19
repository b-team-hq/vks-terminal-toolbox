# VKS Terminal toolbox

The container images that [VKS Terminal](https://github.com/b-team-hq/vks-terminal-vcfa)'s toolbox
pods run, and the programs in them that the VKS Terminal page talks to.
[VKS Terminal for vCenter](https://github.com/b-team-hq/vks-terminal-vcenter) runs the same images.

A toolbox image holds kubectl, helm, k9s and the CLIs for VKS's add-ons on a chiselled Ubuntu 24.04,
one image per Kubernetes minor version. [docs/toolbox.md](docs/toolbox.md) says what is in an image,
and why. [docs/contract.md](docs/contract.md) is the toolbox contract: what VKS Terminal runs and
reads in a toolbox pod, whatever else the image holds.
[docs/build-your-own.md](docs/build-your-own.md) is the guide to a toolbox image of your own, with
your tools or on your base image, and [`runtime/check-image`](runtime/check-image) checks any image
against the contract.

## The parts

Each folder is one part, with a `README.md` and a `Makefile` that builds and tests it.

| Part | What it is | Build | Test |
| --- | --- | --- | --- |
| [auth/](auth/README.md) | vks-terminal-auth, which gives kubectl the user's identity, with `vks-terminal-shell` and `vks-terminal-files` | `make` | `make check` |
| [runtime/](runtime/README.md) | The runtime: the programs that make an image a toolbox, `toolbox` (the pod's command) and `vks-terminal-kubeconfig` with auth's three, as an image to copy from | `make` | `make test` |
| [image/](image/README.md) | The toolbox images: the runtime, on an operating system, with the CLIs | `make` | `make test` |
| [examples/](examples/README.md) | Toolbox images to start one of your own from: a default image with one more tool, and the runtime and kubectl on Photon OS and on Red Hat's UBI | `make` | `make test` |

CI builds and tests the parts a pull request changes; merge once **CI result** is green.

## Versions

The toolbox has one version, in [VERSION](VERSION). An image's tag carries it after the Kubernetes
minor version, such as `vks-terminal:1.36-0.14.0`, and every program in the image reports it.

## Releases

The images are published at `ghcr.io/b-team-hq/vks-terminal/vks-terminal`, and vks-terminal-auth at
`ghcr.io/b-team-hq/vks-terminal/vks-terminal-auth`. Up to 0.13.1 they are the work of
[VKS Terminal's releases](https://github.com/b-team-hq/vks-terminal-vcfa/releases), which built them
from these folders when they were part of that repository. From 0.14.0 on they are this
repository's, and a release also publishes the runtime, at
`ghcr.io/b-team-hq/vks-terminal/vks-terminal-runtime`.

A release is one tag, `v<version>`, on a commit in `main`. GitHub Actions builds and tests
vks-terminal-auth, the runtime with it and every image with the runtime, publishes them, and makes
the GitHub release last. A version is
released once, and a published tag never moves: a run that finds a tag in the registry leaves it as
it is, and stops unless the image there has this workflow's attestation.

The repository needs the GitHub environment `release`, with a required reviewer, before the first
tag. GitHub makes a missing environment by itself, with no reviewer, and the release would then
publish with nobody approving it, so the workflow's first job refuses to go on without one.

1. In a pull request, raise [VERSION](VERSION). Merge it once **CI result** is green.
2. To try the release first, tag a candidate, `v<version>-rc.1` (then `-rc.2`, and so on). It is
   built and published exactly as the release is, as `vks-terminal:<minor>-<version>-rc.1`, and
   its GitHub release is marked a pre-release. The programs in it report `<version>`.
3. Tag `main` and push the tag:

   ```bash
   git fetch origin
   git tag "v$(cat VERSION)" origin/main
   git push origin "v$(cat VERSION)"
   ```

4. Watch the **Release** workflow. It waits for the reviewer of the GitHub environment `release`
   before it builds. If a run fails for a reason outside the code, such as a registry outage, run
   it again with **Re-run failed jobs**. A fault in the code needs a new version, and so does a
   run that pushed an image and could not attest it.

The GitHub release holds vks-terminal-auth's archive, `SHA256SUMS` and `toolbox-images.json`: the
release's name and the digest of every image.
[VKS Terminal](https://github.com/b-team-hq/vks-terminal-vcfa) pins a toolbox by putting that file
at its root, and [VKS Terminal for vCenter](https://github.com/b-team-hq/vks-terminal-vcenter) names
one image by its digest. Neither starts an image by its tag, so a release reaches users only when
those repositories take it up.

`gh attestation verify oci://IMAGE@DIGEST --repo b-team-hq/vks-terminal-toolbox` shows that this
repository's release workflow published an image; for an image up to 0.13.1, name
`b-team-hq/vks-terminal-vcfa`.

## Where this came from

`auth/`, `image/` and `docs/toolbox.md` were part of
[vks-terminal-vcfa](https://github.com/b-team-hq/vks-terminal-vcfa) up to its version 0.13.1, and
came here with their history. In a commit from before this repository began, a pull request number
such as #57 is one of vks-terminal-vcfa's.

## Security

[docs/security.md](docs/security.md) says what the build of an image checks, what guards a release,
how to tell that an image is one of this repository's, and how to scan one.

## Licence

Apache License 2.0: [LICENSE](LICENSE) and [NOTICE](NOTICE). The licences of what an image holds are
in the image, next to each program
([THIRD-PARTY](image/overlay/usr/share/doc/vks-terminal/THIRD-PARTY) says where).
