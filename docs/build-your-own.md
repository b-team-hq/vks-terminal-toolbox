# Build your own toolbox image

VKS Terminal's default toolbox holds kubectl, helm, k9s and the CLIs for VKS's add-ons
([toolbox.md](toolbox.md)). A toolbox of your own can hold other tools, be built on your
organization's base image, and come from your registry. What makes an image a toolbox is
[the toolbox contract](contract.md): the programs VKS Terminal runs in a toolbox pod, at their
paths, and a few lines of the image's configuration. Everything else in the image is yours.

This page is for the administrator who builds that image. It takes three steps: build it, check
it, and install VKS Terminal with it.

## What you need

- podman or docker, to build and check the image on your machine.
- A registry that your Supervisor can pull from **without a pull secret**. A toolbox pod is a
  vSphere Pod with none, so the Supervisor pulls the image as it pulls any other, by its digest.
- A checkout of this repository at the release you build for, for the examples and
  `runtime/check-image`:

  ```bash
  git clone --branch v0.14.0 https://github.com/b-team-hq/vks-terminal-toolbox
  ```

## 1. Build the image

There are two places to start from:

| Start from | When | Example |
| --- | --- | --- |
| A default toolbox image | You want VKS Terminal's own tools and a few more, each of which comes as a file | [`examples/default`](../examples/default/Containerfile) |
| Your base image, with the VKS Terminal runtime | The image must be built on your organization's base, or your tools come from its distribution's packages | [`examples/photon`](../examples/photon/Containerfile), [`examples/ubi`](../examples/ubi/Containerfile) |

Copy the example's `Containerfile` and change it. With docker, name the file:
`docker build -f Containerfile ...`.

### From a default toolbox image

```dockerfile
FROM ghcr.io/b-team-hq/vks-terminal/vks-terminal:1.36-0.14.0

ADD --chmod=0755 https://example.com/my-tool/v1.2.3/my-tool-linux-amd64 /usr/local/bin/my-tool
```

The image keeps the contract because the one it starts from does: its label, environment, user and
command come with `FROM`. Leave them as they are.

- Pin the image you start from by the digest its
  [release](https://github.com/b-team-hq/vks-terminal-toolbox/releases) lists, and check what you
  download against a digest too, as the example does.
- The default images have no package manager. A tool comes as a file: a static binary, or files
  copied from another image with `COPY --from`.
- The image's user is 1000. A `RUN` step that writes to the image needs `USER 0` before it and
  `USER 1000:1000` after it.
- There is one default image per Kubernetes minor version. Start from the one whose kubectl fits
  your clusters ([below](#kubectl-and-your-clusters)).

### From your base image, with the runtime

The runtime, `ghcr.io/b-team-hq/vks-terminal/vks-terminal-runtime`, is an image that holds nothing
but the programs VKS Terminal runs in a toolbox pod ([runtime/](../runtime/README.md)). They are
static programs, so they run on any Linux base. Your image copies it in whole and adds what the
programs need:

```dockerfile
FROM ghcr.io/b-team-hq/vks-terminal/vks-terminal-runtime:0.14.0 AS runtime

FROM registry.example.com/base/photon:5.0

# kubectl, and your tools.
ADD --chmod=0755 https://dl.k8s.io/release/v1.36.8/bin/linux/amd64/kubectl /usr/local/bin/kubectl
RUN tdnf install -y git jq && tdnf clean all

# The runtime, whole: its programs are used by their paths.
COPY --from=runtime / /

# What a toolbox pod takes from the image, since the pod sets none of it.
LABEL vks-terminal.contract="1"
ENV PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin \
    HOME=/home/toolbox \
    KUBECONFIG=/home/toolbox/.kube/config \
    SSL_CERT_FILE=/var/lib/vks-terminal/ca-certificates.crt \
    VKS_TERMINAL_ENV=/opt/vks-terminal/vks-terminal.env \
    VKS_TERMINAL_KUBERNETES=1.36
USER 1000:1000
WORKDIR /home/toolbox
CMD ["/usr/local/bin/toolbox", "start"]
```

What the base image has to bring, all of which Photon OS, UBI, Debian, Ubuntu and their like have
already:

| The base has | Because |
| --- | --- |
| `bash`, on the `PATH` | It is the user's shell |
| `sh`, `env`, `base64`, `dirname`, `mkdir`, `mv` and `rm`, on the `PATH` | VKS Terminal runs them in the pod |
| The distribution's public CAs, as one PEM file | `toolbox start` makes the pod's CA bundle from them. [The contract](contract.md#what-the-programs-need-of-the-image) lists where it looks |

And what you add:

| You add | Notes |
| --- | --- |
| `kubectl`, on the `PATH` | The user's, and the one the pod's kubeconfig is written for |
| The runtime, with `COPY --from=runtime / /` | Take the version of the toolbox your VKS Terminal release runs: `toolbox info` in one of its toolboxes shows it as `vksTerminal`. Pin it by digest |
| The label, `ENV`, `USER` and `CMD` above, as they are | With no `ENTRYPOINT`. A label does not come with `COPY`, so the image sets `vks-terminal.contract` itself, to the contract its runtime keeps |
| `dtach`, on the `PATH`, if you can | Optional. With it a user's shell outlives the terminal connection, and the page returns to it; without it, each connection starts a new shell |
| A line for user 1000 in `/etc/passwd` | Optional. The prompt then has a name to show, and tools that look the user up, such as ssh, work |

## What to know about a toolbox pod

These hold for every toolbox, and decide what works in yours
([the contract](contract.md#what-the-pod-gives-the-image) has the whole list):

- **The root filesystem is read-only.** Only `/home/toolbox` (2 GiB), `/tmp` (1 GiB) and
  `/var/lib/vks-terminal` are writable, and each starts empty. Whatever the image has in
  `/home/toolbox` is hidden by the volume: put defaults for your tools in `/etc`, not in the home
  folder.
- **The user is 1000, without root.** There is no `sudo`, no capability and no privilege
  escalation, so nothing can be installed in a running toolbox. What your users need is in the
  image.
- **The pod runs the image's own command and environment.** `ENV` in the image is the only way to
  set a variable for every shell. `/etc/profile.d/*.sh` runs in each login shell, where the base's
  `/etc/profile` reads it.
- **The platform is `linux/amd64`.**
- **The limits are 2 CPUs and 2 GiB of memory.**

### kubectl and your clusters

kubectl works with clusters one minor version older or newer than itself. VKS Terminal's own
images come one per Kubernetes minor version for that reason. A custom image is one image, so
choose the kubectl in the middle of your clusters' versions, and rebuild when they move on.
`VKS_TERMINAL_KUBERNETES` says which minor version the image is for; `toolbox info` and the login
shell show it.

### Your tools in `toolbox info`

`toolbox info` lists the tools whose version the image records: one file per tool in
`/usr/local/share/vks-terminal/versions/`, named as the tool, with the version on its first line.
The examples record kubectl's that way.

## 2. Check the image

[`runtime/check-image`](../runtime/check-image) checks an image against the contract on your
machine, with podman or docker and no cluster:

```bash
runtime/check-image registry.example.com/tools/my-toolbox:1.0
ENGINE=docker runtime/check-image registry.example.com/tools/my-toolbox:1.0
```

It reads the image's configuration, then starts the image the way each flavor of VKS Terminal
starts a toolbox pod (read-only, as user 1000, with the three volumes and made-up settings) and
runs in it what VKS Terminal runs. It prints one line per check, and ends with one of:

```
== registry.example.com/tools/my-toolbox:1.0 keeps toolbox contract 1
== registry.example.com/tools/my-toolbox:1.0 does not keep the toolbox contract: 2 checks failed (docs/contract.md says what each needs)
```

Each `FAIL` line names what is missing:

| It says | What to do |
| --- | --- |
| `label vks-terminal.contract is ""` | Add `LABEL vks-terminal.contract="1"` |
| `CMD is ... and ENTRYPOINT ...` | Set `CMD ["/usr/local/bin/toolbox", "start"]`. A base image's `ENTRYPOINT` is cleared with `ENTRYPOINT []` |
| `USER is ...`, `ENV ... is ...` | Set the line as it is in the example |
| `it does not say vks-terminal: ready`, and a log | The log says why. `the image has no public CAs`: install the base's CA certificates package. A message that `/usr/local/bin/toolbox` was not found: the runtime was not copied in |
| `/usr/local/bin/vks-terminal-... says ""` | The runtime was copied in part, or something later in the build replaced it. Copy it whole, after your tools |
| `kubectl is not on the PATH`, or another program | Install it, or add its folder to `ENV PATH` |
| `bash -l does not start, or fails in /etc/profile` | A script in `/etc/profile.d` fails for user 1000 or on a read-only filesystem |

What it cannot see: that your tools are the ones you want, that they work as user 1000 on a
read-only filesystem, and that kubectl fits your clusters. Try your tools once in a container
started the same way (with docker, leave out `--read-only-tmpfs=false`):

```bash
toolbox=$(podman run -d --read-only --read-only-tmpfs=false --user 1000:1000 --cap-drop all \
  --security-opt no-new-privileges \
  --tmpfs /var/lib/vks-terminal:mode=0777 --tmpfs /home/toolbox:mode=0777 --tmpfs /tmp:mode=0777 \
  registry.example.com/tools/my-toolbox:1.0)
podman exec -it "$toolbox" bash -l
podman rm -f "$toolbox"
```

It has no cluster to reach, so kubectl has no context there.

## 3. Push it and install VKS Terminal with it

Push the image to your registry and note its digest. VKS Terminal starts a toolbox by digest only,
so that the image your users get is the one you checked:

```bash
podman push --digestfile digest registry.example.com/tools/my-toolbox:1.0
echo "registry.example.com/tools/my-toolbox@$(cat digest)"
```

`docker push` prints the digest as its last line.

| Flavor | How |
| --- | --- |
| [VKS Terminal for vCenter](https://github.com/b-team-hq/vks-terminal-vcenter#readme) | Install or upgrade with `--toolbox-image registry.example.com/tools/my-toolbox@sha256:...` |
| [VKS Terminal](https://github.com/b-team-hq/vks-terminal-vcfa#readme) (VCF Automation), from 0.14.0 on | Install the portal plugin with `plugin --toolbox-image registry.example.com/tools/my-toolbox@sha256:...`, and pass it on every later install of the plugin: one without it goes back to that release's default images. The one image serves the clusters of every Kubernetes minor version, and `--registry` does not move it. Up to 0.13.1 the page runs only the default images of its release |

Changing the image costs your users the toolboxes they have, with the files in them, so tell them
first, as before an upgrade:

- **VKS Terminal for vCenter** ends every user's toolbox as the installer finishes: the change
  restarts its server, which then deletes every toolbox pod. Users sign in again and get a toolbox
  of the new image.
- **VKS Terminal** (VCF Automation) keeps a toolbox a user already has, running the image it was
  made with. It gets none of the user's session until the user recreates it, which deletes the
  files in it.

VKS Terminal from 0.14.0 on and VKS Terminal for vCenter from 0.7.0 on read the contract number your
image prints when a pod starts, and give no session to an image whose contract they do not know: the
user sees a message for whoever manages VKS Terminal, and no terminal. That happens when the image
keeps a newer contract than your VKS Terminal knows, or one it no longer does; `check-image` says
which contract an image keeps.

## Keep it current

Rebuild, check and install again when:

- **VKS Terminal has a new release.** Take the runtime (or the default image) of its toolbox
  version. A release whose VKS Terminal needs a newer contract says so, and that release's
  `check-image` checks for it.
- **Your base image or a tool has a fix.** The default images are rebuilt with every toolbox
  release; yours are rebuilt when you rebuild them.
- **Your clusters move to a newer Kubernetes.**

This repository's releases attest the images they publish, the runtime included:
`gh attestation verify oci://IMAGE@DIGEST --repo b-team-hq/vks-terminal-toolbox` shows that its
release workflow published the image you start from. An image you build is yours to scan, sign and
vouch for: it holds your users' tokens while they work, as the default one does.
