# The toolbox contract

Version 1.

What [VKS Terminal](https://github.com/b-team-hq/vks-terminal-vcfa) (the page, in VCF Automation)
and [VKS Terminal for vCenter](https://github.com/b-team-hq/vks-terminal-vcenter) (its server)
expect of a toolbox image, and what they give its pod. An image that keeps this is a toolbox,
whatever else it holds: the operating system and the CLIs are contents
([toolbox.md](toolbox.md)), and no part of the contract.

Everything either of them runs or reads in a toolbox pod is on this page. If you find something
they use that is not here, that is a fault in this page: please report it.

## The number

The contract has a number, and this page describes contract **1**.

- `toolbox start` prints it first, on standard output: `vks-terminal: contract 1`.
- The image carries it as its label `vks-terminal.contract`.

The number goes up by one when an image that kept the contract as it was might not keep it as it
is now: something here is added that an image must have, or something an image may rely on is
taken away or changes its meaning. A clearer wording, or a new program that VKS Terminal asks
for before it uses it (as it does with `vks-terminal-files --version`), does not change the
number.

An image whose log has no such line is from before the contract had a number: the toolbox images
up to 0.13.1. They keep everything below but that line and the label.

## What the pod gives the image

VKS Terminal makes one pod per user, with one container, `toolbox`, and nothing the image could
not count on:

| | VCF Automation | vCenter |
| --- | --- | --- |
| Command and arguments | The image's own. The page refuses its session token to a pod that sets either | The image's own |
| Environment | The image's own. The page refuses its session token to a pod that sets any | The image's own |
| User | 1000:1000, never root, no privilege escalation, every capability dropped, seccomp `RuntimeDefault` | 1000:1000 with `fsGroup` 1000, never root, no privilege escalation, every capability dropped |
| Root filesystem | Read-only | Read-only |
| `/var/lib/vks-terminal` | Writable, in memory, 16 MiB | The same |
| `/home/toolbox` | Writable, 2 GiB | The same |
| `/tmp` | Writable, 1 GiB | The same |
| `/opt/vks-terminal` | The pod's settings, read-only ([below](#the-settings)) | Not there |
| Limits | 2 CPUs, 2 GiB of memory, 4 GiB of ephemeral storage | The same |
| When the command ends | Restarted, unless it exits 0 (`restartPolicy: OnFailure`) | Restarted (`restartPolicy: Always`) |
| Service account token, service variables | None | None |
| Pull | By digest, with no pull secret | By digest, with no pull secret |

The pod runs on `linux/amd64`. Nothing else in the root filesystem is writable, so whatever a
program writes goes to one of the three volumes.

## What the image must have

### Its configuration

The pod sets no environment, user or command, so the image does:

| In the image's configuration | Value |
| --- | --- |
| `CMD` | `["/usr/local/bin/toolbox", "start"]`, with no `ENTRYPOINT` |
| `USER` | `1000:1000` |
| `ENV HOME` | `/home/toolbox` |
| `ENV KUBECONFIG` | `/home/toolbox/.kube/config` |
| `ENV SSL_CERT_FILE` | `/var/lib/vks-terminal/ca-certificates.crt` |
| `ENV VKS_TERMINAL_ENV` | `/opt/vks-terminal/vks-terminal.env` |
| `ENV PATH` | With `/usr/local/bin` in it |
| `LABEL vks-terminal.contract` | `1` |

`ENV VKS_TERMINAL_KUBERNETES`, the Kubernetes minor version the image's kubectl is for, such as
`1.36`, is optional: `toolbox info` and the login shell's first lines show it.

### The start

`toolbox start` is the pod's first process. VKS Terminal reads the pod's log and waits for one of
two lines on standard output:

| Line | Means |
| --- | --- |
| `vks-terminal: contract 1` | The first line on standard output, whatever follows: the contract the image keeps. A pod's log mixes standard output and standard error, so a line of standard error can come before it there: look for the line, as for the other two, not at the log's first line |
| `vks-terminal: ready` | The pod can take terminals |
| `vks-terminal: install failed` | It cannot. The lines before it, on standard error, say why, and VKS Terminal shows them |

Before it prints `ready`, `toolbox start`:

1. Checks that the three volumes are writable.
2. Writes the CA bundle `/var/lib/vks-terminal/ca-certificates.crt` (`SSL_CERT_FILE`): the image's
   public CAs ([where it looks for them](#what-the-programs-need-of-the-image)), then `ca.crt` from
   the settings if the pod has one.
3. Runs `vks-terminal-auth setup` if the pod has settings, which writes the kubeconfig.

After either line it stays up, reaps the processes handed to it, and exits 0 at once on SIGTERM or
SIGINT. With [idle settings](#the-settings) it also ends a pod nobody uses: it prints
`vks-terminal: ended ...`, forgets the session and exits 0. The page takes a pod that succeeded
for one that ended unused, so the command exits 0 for no other reason while the pod lives.

### The programs

At these paths, each a static program with no need of anything else in the image, unless said:

| Program | Used by | How it is run |
| --- | --- | --- |
| `/usr/local/bin/toolbox` | Both | `toolbox start`, the image's command. (`toolbox info` is for the user, and no part of the contract.) |
| `/usr/local/bin/vks-terminal-shell` | Both | `vks-terminal-shell --version` prints `vks-terminal-shell VERSION`. `vks-terminal-shell USER ROWS COLS` is the command of every terminal connection, on a TTY: the user's `bash -l`, ROWS by COLS characters, with `TERM=xterm-256color`. With `dtach` on the `PATH` the shell runs under it, with its socket at `/tmp/vks-terminal/USER`, and outlives the connection; without, it ends with the connection. USER is lower case letters, digits, `.`, `_` and `-` |
| `/usr/local/bin/vks-terminal-files` | Both | `vks-terminal-files --version` prints `vks-terminal-files VERSION`. `vks-terminal-files put` reads a JSON header line and then the files' bytes on standard input, writes the files under `/home/toolbox`, and answers with JSON lines on standard output. It takes nothing in its arguments |
| `/usr/local/bin/vks-terminal-auth` | VCF Automation | `vks-terminal-auth token` reads the user's session token, one line, on standard input, for the connection named in `$VKS_TERMINAL_ATTACHMENT`. `vks-terminal-auth release`, with that variable and the shell's socket in `$VKS_TERMINAL_SHELL`, removes the token or keeps it, and prints `removed` or `kept`. `vks-terminal-auth forget` removes it. The page runs the first two through `env`. In the pod, `toolbox start` runs `vks-terminal-auth setup` and `forget`, and kubectl runs `vks-terminal-auth credential` |
| `vks-terminal-kubeconfig`, on the `PATH` | vCenter | `vks-terminal-kubeconfig replace OLD NEW` puts kubeconfig NEW in place of OLD, keeping the user's current context and namespaces. Exit status 2 means it has no `replace`, and the server then does the same with kubectl |

The header and answers of `vks-terminal-files put` are
[VKS Terminal's upload protocol](https://github.com/b-team-hq/vks-terminal-vcfa/blob/main/docs/architecture.md#uploads);
the files vks-terminal-auth keeps are listed with it ([auth/README.md](../auth/README.md)).

### What the programs need of the image

| On the `PATH` | Needed for |
| --- | --- |
| `bash` | The user's shell, `bash -l` |
| `kubectl` | The user, and the kubeconfig the pod is given. On VCF Automation it runs `vks-terminal-auth credential`; on vCenter it reads token files in `/var/lib/vks-terminal` |
| `sh`, `env` | The commands VKS Terminal runs: `env VAR=value PROGRAM ...` and, on vCenter, `sh -c SCRIPT` |
| `base64`, `dirname`, `mkdir`, `mv`, `rm` | vCenter's setup script, which writes the kubeconfig and the token files |
| `dtach` | Optional: shells that outlive the connection |

And in the filesystem:

| Path | Needed for |
| --- | --- |
| The distribution's public CAs, in one PEM file | What `toolbox start` puts in the CA bundle. It takes the first of these that holds a certificate: `/etc/ssl/certs/ca-certificates.crt` (Debian, Ubuntu), `/etc/pki/tls/certs/ca-bundle.crt` (Photon OS, Fedora, RHEL and UBI), `/etc/ssl/ca-bundle.pem` (openSUSE), `/etc/pki/tls/cacert.pem`, `/etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem`, `/etc/ssl/cert.pem` (Alpine). With none, the start fails and says so |
| `/proc` | How `toolbox start` tells a toolbox in use from an unused one, and `vks-terminal-shell` one shell's connections from another's |

A login shell reads `/etc/profile` as in any image. Where that reads `/etc/profile.d/*.sh`, as
most do, the runtime's `vks-terminal.sh` prints `toolbox info --brief` and gives the shell a
`clear` if the image has none; nothing in VKS Terminal reads it.

Nothing here needs a line for user 1000 in `/etc/passwd`, and none of the paths the pod mounts
volumes at has to be in the image. With a line in `/etc/passwd` the prompt has a name to show, and
tools that look the user up, such as ssh, work.

## The settings

Only a pod made by the VCF Automation page has them, in `/opt/vks-terminal`, from a ConfigMap of
the pod's name:

| File | Holds |
| --- | --- |
| `vks-terminal.env` | `KEY='value'` lines, read and never run, the values only of `A-Z a-z 0-9 . _ : / @ + -`. The keys: `VCFA_URL`, `ORG`, `PROJECT`, `NAMESPACE`, `NAMESPACE_ENDPOINT`, `CLUSTER`, `CLUSTER_UID`, `CLUSTER_SERVER`, and optionally `PINNIPED_AUTHENTICATOR` |
| `cluster-ca.crt` | The cluster's CA, in PEM |
| `ca.crt` | VCF Automation's CA, in PEM, if the plugin was installed with one |
| `toolbox-idle.env` | `IDLE_HOURS='n'` and `BUSY_HOURS='n'`: when `toolbox start` ends an unused pod (0: never) |

A pod without settings is VKS Terminal for vCenter's: its server writes the kubeconfig and the
token files itself, and deletes the pod when the user signs out.

## What VKS Terminal checks

- **The image.** Both start an image by its digest, and treat a pod that runs any other as not
  theirs. The VCF Automation page gives the user's session token only to a pod that runs the image
  it would start, with the image's own command and environment and only the volumes above.
- **The start.** A pod is ready when its log has `vks-terminal: ready`.
- **The programs.** Before the first terminal, and before the first upload, VKS Terminal runs
  `vks-terminal-shell --version` and `vks-terminal-files --version`. Without the first it falls
  back to a script that needs `dtach`, `ps`, `setsid` and `stty`; without the second it says that
  uploads are not available.

## Checking an image

[`runtime/check-image`](../runtime/check-image) checks an image against this page with podman or
docker: its configuration, and then, started as each flavor of VKS Terminal starts a toolbox pod,
the lines it prints, the programs, what they need and what `toolbox start` leaves. It reaches no
cluster. [`examples/`](../examples/README.md) has toolbox images on Photon OS and on Red Hat's UBI
that pass it, and [build-your-own.md](build-your-own.md) is the guide to making one.

```bash
runtime/check-image registry.example.com/tools/my-toolbox@sha256:...
```

## Changes

| Contract | Toolbox | What changed |
| --- | --- | --- |
| 1 | 0.14.0 | The first numbered contract: what the images up to then kept, with the `contract` line and label added |
