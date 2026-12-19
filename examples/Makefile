# Builds and checks the example toolbox images with podman: one per folder here, tagged with its
# folder's name and the toolbox's version (../VERSION), such as vks-terminal-example:photon-0.14.0.
# photon/ and ubi/ are toolboxes on another base than the default images', made with the runtime;
# default/ is a default image with one more tool.
#
#   make                build the VKS Terminal runtime (../runtime), then photon and ubi with it
#   make test           check that each of them keeps the toolbox contract (../runtime/check-image)
#   make photon         build one example; make test-photon checks it
#   make default        build default/ on a default toolbox image; make test-default checks it
#
# Variables, on the command line or in the environment:
#   REPOSITORY     the images' repository (default vks-terminal-example)
#   RUNTIME_IMAGE  a runtime image to use instead of building ../runtime, such as a release's
#   DEFAULT_IMAGE  the default toolbox image that default/ starts from, such as one that
#                  make -C ../image built (default: the release its Containerfile names)

REPOSITORY ?= vks-terminal-example
EXAMPLES := $(filter-out default,$(sort $(patsubst %/Containerfile,%,$(wildcard */Containerfile))))
VERSION := $(shell cat ../VERSION)

# Without RUNTIME_IMAGE, the examples carry the runtime built from this checkout.
ifdef RUNTIME_IMAGE
RUNTIME :=
else
RUNTIME := runtime
RUNTIME_IMAGE := localhost/vks-terminal-runtime:$(VERSION)
endif

TESTS := $(addprefix test-,$(EXAMPLES))
.PHONY: build test runtime default test-default $(EXAMPLES) $(TESTS)

build: $(EXAMPLES)
test: $(TESTS)

runtime:
	$(MAKE) -C ../runtime REPOSITORY=vks-terminal-runtime

$(EXAMPLES): $(RUNTIME)
	podman build --platform linux/amd64 --build-arg RUNTIME_IMAGE=$(RUNTIME_IMAGE) \
	  -t $(REPOSITORY):$@-$(VERSION) $@

$(TESTS): test-%:
	../runtime/check-image $(REPOSITORY):$*-$(VERSION)

default:
	podman build --platform linux/amd64 $(if $(DEFAULT_IMAGE),--build-arg BASE=$(DEFAULT_IMAGE)) \
	  -t $(REPOSITORY):default-$(VERSION) default

test-default:
	../runtime/check-image $(REPOSITORY):default-$(VERSION)
