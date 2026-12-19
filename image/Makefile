# Builds and tests the VKS toolbox images with podman: one per Kubernetes minor version (each set in
# clis/), tagged with it and VKS Terminal's version (../VERSION), such as vks-terminal:1.36-0.7.0.
#
#   make                build the VKS Terminal runtime (../runtime, which builds vks-terminal-auth,
#                       ../auth, first), then every image with it
#   make test           check that each image keeps the toolbox contract (../runtime/check-image),
#                       then start it as a VKS Terminal pod starts it and check what it holds
#                       (tests/run)
#   make 1.36           build one image; make test-1.36 tests it
#
# Variables, on the command line or in the environment:
#   REPOSITORY   the images' repository, such as registry.example.com/vks-terminal/vks-terminal
#                (default vks-terminal)
#   KUBERNETES   the Kubernetes minor versions (default: every set in clis/)
#   RUNTIME_IMAGE  a runtime image to use instead of building ../runtime, such as a release's, by
#                digest
#   AUTH_IMAGE   without RUNTIME_IMAGE: a vks-terminal-auth image for ../runtime to use instead of
#                building ../auth
#   JOBS         how many of a Containerfile's stages podman builds at once (default 1). The
#                stages that do not need each other (os, clis; the runtime's Go programs) then build
#                side by side; the layers are the same either way.

REPOSITORY ?= vks-terminal
KUBERNETES ?= $(sort $(notdir $(wildcard clis/[0-9]*)))
JOBS ?= 1
VERSION := $(shell cat ../VERSION)

# Without RUNTIME_IMAGE, the images carry the runtime built from this checkout.
ifdef RUNTIME_IMAGE
RUNTIME :=
else
RUNTIME := runtime
RUNTIME_IMAGE := localhost/vks-terminal-runtime:$(VERSION)
endif

BUILDS := $(KUBERNETES)
TESTS := $(addprefix test-,$(KUBERNETES))
.PHONY: build test runtime $(BUILDS) $(TESTS)

build: $(BUILDS)
test: $(TESTS)

# AUTH_IMAGE and JOBS reach ../runtime's make through the environment or the command line.
runtime:
	$(MAKE) -C ../runtime REPOSITORY=vks-terminal-runtime

# --timestamp 0 dates every file in the image 1970, so that separate builds of the same sources (the
# release builds each image in its own job) give the same layers, which the images then share.
# Built one after another here, the images after the first take every stage but the last step from
# the first one's build.
$(BUILDS): $(RUNTIME)
	podman build --platform linux/amd64 --timestamp 0 --jobs $(JOBS) \
	  --build-arg RUNTIME_IMAGE=$(RUNTIME_IMAGE) --build-arg VERSION=$(VERSION) --build-arg KUBERNETES=$@ \
	  -t $(REPOSITORY):$@-$(VERSION) .

$(TESTS): test-%:
	../runtime/check-image $(REPOSITORY):$*-$(VERSION)
	tests/run $(REPOSITORY):$*-$(VERSION) $*
