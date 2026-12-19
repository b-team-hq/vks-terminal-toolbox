# Builds and checks the example toolbox images with podman: one per folder here, each a toolbox on
# another base than the default images', tagged with its folder's name and the toolbox's version
# (../VERSION), such as vks-terminal-example:photon-0.14.0.
#
#   make                build the VKS Terminal runtime (../runtime), then every example with it
#   make test           check that each example keeps the toolbox contract (../runtime/check-image)
#   make photon         build one example; make test-photon checks it
#
# Variables, on the command line or in the environment:
#   REPOSITORY     the images' repository (default vks-terminal-example)
#   RUNTIME_IMAGE  a runtime image to use instead of building ../runtime, such as a release's

REPOSITORY ?= vks-terminal-example
EXAMPLES := $(sort $(patsubst %/Containerfile,%,$(wildcard */Containerfile)))
VERSION := $(shell cat ../VERSION)

# Without RUNTIME_IMAGE, the examples carry the runtime built from this checkout.
ifdef RUNTIME_IMAGE
RUNTIME :=
else
RUNTIME := runtime
RUNTIME_IMAGE := localhost/vks-terminal-runtime:$(VERSION)
endif

TESTS := $(addprefix test-,$(EXAMPLES))
.PHONY: build test runtime $(EXAMPLES) $(TESTS)

build: $(EXAMPLES)
test: $(TESTS)

runtime:
	$(MAKE) -C ../runtime REPOSITORY=vks-terminal-runtime

$(EXAMPLES): $(RUNTIME)
	podman build --platform linux/amd64 --build-arg RUNTIME_IMAGE=$(RUNTIME_IMAGE) \
	  -t $(REPOSITORY):$@-$(VERSION) $@

$(TESTS): test-%:
	../runtime/check-image $(REPOSITORY):$*-$(VERSION)
