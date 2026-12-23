VERSION := $(shell cat VERSION)
NAME    := docker-tor-browser
PREFIX  ?= /usr
DESTDIR ?=

LIBDIR  := $(DESTDIR)$(PREFIX)/lib/$(NAME)
BINDIR  := $(DESTDIR)$(PREFIX)/bin
DATADIR := $(DESTDIR)$(PREFIX)/share
ICONS   := 16 24 32 48 64 128 256 512
BUILDER := $(NAME)-packaging

.PHONY: all install package icons lint test bump clean

all:

install:
	install -d $(LIBDIR)/configs $(LIBDIR)/keys $(BINDIR)
	install -m755 run.sh $(LIBDIR)/run.sh
	install -m644 VERSION Dockerfile .dockerignore $(LIBDIR)/
	install -m644 configs/policies.json $(LIBDIR)/configs/
	install -m644 keys/tbb-signing-key.asc $(LIBDIR)/keys/
	ln -sf ../lib/$(NAME)/run.sh $(BINDIR)/$(NAME)
	install -Dm644 assets/$(NAME).desktop $(DATADIR)/applications/$(NAME).desktop
	install -Dm644 assets/$(NAME).svg $(DATADIR)/icons/hicolor/scalable/apps/$(NAME).svg
	for s in $(ICONS); do \
		install -Dm644 assets/icons/$$s.png \
			$(DATADIR)/icons/hicolor/$${s}x$${s}/apps/$(NAME).png || exit 1; \
	done

# deb and rpm in dist/, built in a container
package:
	docker build -t $(BUILDER) packaging
	docker run --rm -u "$$(id -u):$$(id -g)" -e HOME=/tmp -v "$(CURDIR):/src" $(BUILDER) packaging/build.sh

icons:
	for s in $(ICONS); do \
		rsvg-convert -w $$s -h $$s assets/$(NAME).svg -o assets/icons/$$s.png || exit 1; \
	done

lint:
	docker build -t $(BUILDER) packaging
	docker run --rm -v "$(CURDIR):/src:ro" $(BUILDER) sh -c \
		'shellcheck run.sh packaging/*.sh tests/*.sh && desktop-file-validate assets/*.desktop'

test:
	tests/smoke.sh

# set VERSION to the latest stable Tor Browser
bump:
	curl -fsS https://aus1.torproject.org/torbrowser/update_3/release/download-linux-x86_64.json \
		| sed -n 's/.*"version" *: *"\([0-9.]*\)".*/\1/p' | grep . > VERSION.new
	mv VERSION.new VERSION
	cat VERSION

clean:
	rm -rf dist
