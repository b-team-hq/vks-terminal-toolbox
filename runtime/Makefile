# Builds the VKS Terminal runtime image with podman: the programs and files that make an image a
# toolbox (Containerfile), tagged with VKS Terminal's version (../VERSION), such as
# vks-terminal-runtime:0.14.0. The toolbox images (../image) copy it in.
#
#   make                build vks-terminal-auth (../auth), then the runtime with it; the build also
#                       checks and builds toolbox, vks-terminal-kubeconfig, vks-terminal-shell and
#                       vks-terminal-files (../auth/cmd/)
#   make test           check what the image holds (tests/run)
#
# Variables, on the command line or in the environment:
#   REPOSITORY   the image's repository, such as
#                registry.example.com/vks-terminal/vks-terminal-runtime (default
#                vks-terminal-runtime)
#   AUTH_IMAGE   a vks-terminal-auth image to use instead of building ../auth, such as a release's,
#                by digest
#   JOBS         how many of the Containerfile's stages podman builds at once (default 1)

REPOSITORY ?= vks-terminal-runtime
JOBS ?= 1
VERSION := $(shell cat ../VERSION)
# Go, for toolbox, vks-terminal-kubeconfig, vks-terminal-shell and vks-terminal-files: the image
# ../auth builds with, pinned there.
GO_IMAGE := $(shell sed -n 's/^GO_IMAGE := //p' ../auth/Makefile)

# Without AUTH_IMAGE, the runtime carries vks-terminal-auth built from this checkout.
ifdef AUTH_IMAGE
AUTH :=
else
AUTH := auth
AUTH_IMAGE := localhost/vks-terminal-auth:$(VERSION)
endif

.PHONY: build test auth

# --timestamp 0 dates every file in the image 1970, so that separate builds of the same sources give
# the same layer.
build: $(AUTH)
	podman build --platform linux/amd64 --timestamp 0 --jobs $(JOBS) --build-arg AUTH_IMAGE=$(AUTH_IMAGE) \
	  --build-context auth-source=../auth \
	  --build-arg GO_IMAGE=$(GO_IMAGE) --build-arg VERSION=$(VERSION) \
	  -t $(REPOSITORY):$(VERSION) .

auth:
	$(MAKE) -C ../auth

test:
	tests/run $(REPOSITORY):$(VERSION)
