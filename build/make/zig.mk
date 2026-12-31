# ==============================================================================
# Zig
# ==============================================================================

# ----- Alias
.PHONY: zig

zig: zig.install ## TODO Document
# TODO: test:: ...
clean:: zig.clean
clean.deep:: zig.clean.deep


# ----- Build
.PHONY: zig.generate zig.install

zigBuildFlags += --prefix build/zig/out
zigBuildFlags += --cache-dir build/zig/cache
zigBuildFlags += --pkg-dir build/zig/pkg

zig.generate: ## TODO Document
	$(cmdZig) build generate $(zigBuildFlags)

zig.install: ## TODO Document
	$(cmdZig) build install $(zigBuildFlags)


# ----- Test
# TODO


# ----- Clean
.PHONY: zig.clean zig.clean.deep

zig.clean: ## TODO Document
	rm --recursive build/zig/out > /dev/null 2>&1 || true

zig.clean.deep: ## TODO Document
	rm --recursive build/zig/out build/zig/cache build/zig/pkg > /dev/null 2>&1 || true
