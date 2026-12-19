# Security of the toolbox images

What the build of the images checks, how a release is made and how to tell that an image is one,
how to scan an image, and whose software is in it. This page is about the images. What VKS Terminal
does with a toolbox pod (whose session it gets, how the pod is locked down, what a user of it can
and cannot reach) is in each flavor's own page:
[VKS Terminal](https://github.com/b-team-hq/vks-terminal-vcfa/blob/main/docs/security.md), in VCF
Automation, and
[VKS Terminal for vCenter](https://github.com/b-team-hq/vks-terminal-vcenter/blob/main/docs/security.md).

## What runs in the pod

- **Built once, checked, never downloaded at start.** The image's CLIs are pinned by checksum when
  it is built. Nothing is downloaded or installed when the pod starts: `toolbox start` writes the
  CA bundle and the kubectl contexts from the settings the pod was given, and stays up.
- **No credential in the image.** The image holds no token, key or kubeconfig. kubectl acts as the
  user, with what VKS Terminal passes into the running pod, which is kept in a volume in memory
  ([the contract](contract.md)).
- **It is made to run with nothing to spare:** as user 1000, on a read-only root filesystem,
  without capabilities or a service account token. Whether a pod really runs that way is up to
  what creates it; both flavors do, and their pages say what a vSphere Pod enforces.

## What the image build checks

The build downloads the CLIs and the pieces of Ubuntu, and checks each:

| Download | Checked by |
| --- | --- |
| aqua | Its SHA-256 |
| Chisel, and the chisel-releases commit | Chisel's SHA-384, the commit archive's SHA-256 |
| Each CLI | Its checksum in its set's `aqua-checksums.json` (SHA-256; SHA-512 for yq), and where a project signs its releases, the signature too: Cosign for cmctl, imgpkg, kubectl and yq, SLSA provenance for argocd. Antrea publishes no checksum file; antctl's SHA-256 is the digest GitHub recorded for the uploaded file. |
| Ubuntu 24.04, the build stages' base | Its digest in [`image/Containerfile`](../image/Containerfile) |
| The Go image that builds this repository's own programs | Its digest in [`auth/Makefile`](../auth/Makefile) |
| vks-terminal-auth and the [runtime](../runtime/README.md)'s other programs | Not downloaded: built from the same commit, with Go's standard library alone. vks-terminal-auth is built without network access, and its build is reproducible. |

The Ubuntu packages are not pinned: Chisel takes each from Ubuntu's noble, noble-updates and
noble-security pockets, so every rebuild picks up Ubuntu's security fixes. A released image does
not change, so it has the fixes of the day it was built: a newer release is how an image gets
later ones.

## Building and releasing

[Releases](../README.md#releases), in the README, has the steps. What guards a release
(`.github/workflows/release.yml`):

- **Nothing that builds can publish.** vks-terminal-auth, the runtime and the images are built and
  tested in jobs with a read-only token that log in to no registry. One job pushes what those
  jobs saved, and builds nothing. The workflow grants nothing by default; each job names what it
  may do.
- **A build job can still change what it builds.** Its read-only token keeps a compromised
  download from publishing anything itself, not from altering the image that the publish job then
  pushes: the checks above are what guard that.
- **A release waits for a person.** The job every other one waits for runs in the GitHub
  environment `release`, so nothing is built or published until its reviewer approves the run. A
  job before it stops the run unless that environment has a required reviewer: GitHub makes a
  missing environment by itself, with nobody to approve.
- **A published tag never moves.** A run that finds a tag in the registry does not push it again,
  and stops unless the image there has this workflow's attestation.
- **GitHub Actions are pinned by commit.**
- **Provenance.** Every image a release pushes gets GitHub's build provenance, in the same run:

  ```bash
  gh attestation verify oci://ghcr.io/b-team-hq/vks-terminal/vks-terminal@sha256:DIGEST --repo b-team-hq/vks-terminal-toolbox
  ```

  shows that this repository's release workflow published it. The images up to 0.13.1 were built
  and attested by VKS Terminal's releases, when these folders were part of that repository: for
  those, name `--repo b-team-hq/vks-terminal-vcfa`. The release's files (vks-terminal-auth's
  archive, `SHA256SUMS`, `toolbox-images.json`) are attested too: `gh attestation verify FILE
  --repo b-team-hq/vks-terminal-toolbox`. So are the images `vks-terminal-auth` and
  `vks-terminal-runtime`, under their own names in place of `vks-terminal`.
- **Tags are not what users run.** VKS Terminal starts an image only by the digest its own release
  pins (`toolbox-images.json` there), and VKS Terminal for vCenter by the digest in its settings.
  Whoever can push to the images' repository on ghcr.io can add a tag, and cannot change what an
  installed VKS Terminal starts.

## An image of your own

[Build your own toolbox image](build-your-own.md) is the guide. Such an image is yours to vouch
for: its pods get what a default toolbox gets, the user's session or tokens. This repository's
attestation covers the runtime image you copy the programs from, or the default image you build
on, by the digest you name in your `Containerfile`; it says nothing about the image you build.
[`runtime/check-image`](../runtime/check-image) checks that an image keeps the toolbox contract,
which is about whether VKS Terminal can run it, not about what else is in it. Both flavors take an
image of your own only by its digest.

## Scanning the image

The images hold no package manager and no dpkg database of the usual kind. Scanners see the Ubuntu
packages because [`image/os/dpkg-status`](../image/os/dpkg-status) writes, from Chisel's manifest,
one dpkg record per package in `/var/lib/dpkg/status.d/` (with the package's `Source`, which
Ubuntu's security data is keyed on), plus a `PACKAGE.md5sums` listing its files, as distroless
images do. Without the file lists, Grype matched binaries such as `/usr/bin/jq` and `gzip` against
upstream vulnerabilities that Ubuntu has patched.

`toolbox info`, in a toolbox, lists every CLI and its version
([what it shows](toolbox.md#toolbox-info)).

## Licences and third-party code

This repository's own programs are Broadcom's, under the Apache License 2.0 ([LICENSE](../LICENSE),
[NOTICE](../NOTICE)); they use Go's standard library only, and the image carries Go's licence for
the statically linked standard library.

The images hold third-party software.
[`/usr/share/doc/vks-terminal/THIRD-PARTY`](../image/overlay/usr/share/doc/vks-terminal/THIRD-PARTY)
in each image says where every part's licence is:

| Part | Licences | Where the image carries them |
| --- | --- | --- |
| The CLIs | Apache 2.0, except yq (MIT) | Each project's licence and notice files, in `/usr/share/doc/<cli>/`. [`image/licenses/update`](../image/licenses/update) takes them from each project's source at the version the image carries; CI checks them, and the build stops at a CLI without them. |
| The Ubuntu packages | GPL, LGPL, BSD, MIT and others | Each package's `copyright` file, in `/usr/share/doc/<package>/`, which Canonical's slice definitions always include. The source of each is in Ubuntu's archive, by the source package and version in its dpkg record. |

The CLIs are their projects' release binaries. Like those releases, the image carries each
project's licence and notices, not those of the Go modules each binary is built from.
