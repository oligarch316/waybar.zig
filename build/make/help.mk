# ==============================================================================
# Help
# › Default formatting definitions
# › Target-specific info prefixes
# › Variable printing
# › Help text
# ==============================================================================

# ----- Format
# › printf $(formatInfo)       <label> <message>
# › printf $(formatHelpLabel)  <label>
# › printf $(formatHelpTarget) <name>  <description>

formatInfo       = %-10s %s
formatHelpLabel  = %s
formatHelpTarget = %-18s %s


# ----- Inform
# › $(call inform,<text>)

nix.%: inform = $(info $(shell printf "$(formatInfo)" "nix›" "$(1)"))
zig.%: inform = $(info $(shell printf "$(formatInfo)" "zig›" "$(1)"))


# ----- Print
.PHONY: print

print.%: ; @echo "$($*)" ## Print the Makefile variable named <%>


# ----- Help
.PHONY: help help.general

# Display according to `formatHelpTarget`
helpAction = { printf "  $(formatHelpTarget)\n", $$1, $$NF }

# Match "target" lines containing a trailing "## Help text..." comment
#
# (1) Beginning of line
# (2) Ignore lines where 1st character is <tab> or <hash>
# (3) Target name matching one-or-more of any character(s) (?=lazy)
# (4) <colon> separator
# (5) Dependency list matching zero-or-more of any character(s) (?=lazy)
# (6) <hash><hash> separator
# (7) Help text matching one-or-more of any character(s)
# (8) End of line
#
#   (1)  (2)      (3)     (4)          (5)          (6)        (7)      (8)
# /  ^ [^\t#]     .+?      :           .*?           ##        .+        $  /
#    │    │  ┌─────┴──────┐│ ┌──────────┴──────────┐┌┴─┐┌───────┴───────┐│
#            example.target: example.dependencies... ## Example help text
#
helpPattern = /^[^\t\#].+?:.*?\#\#.+$$/

# Separate by <colon> OR <hash><hash>
#
#      $1                   $2                       $3 ($NF)
# ┌─────┴──────┐  ┌──────────┴───────────┐    ┌───────┴───────┐
# example.target: example.dependencies ... ## Example help text
#
helpSeparator = :|\#\#

# User-facing targets
helpTargets := $(MAKEFILE_LIST:%=_help/%)

help:   $(helpTargets)     ## Print help information
help.%: _help/build/make/%.mk ; ## Print help information for section <%>

# Special case override for top-level `Makefile`
help.general: _help/Makefile ;

# Section labels
_help/Makefile:           helpLabel = General
_help/build/make/zig.mk:  helpLabel = Zig
_help/build/make/nix.mk:  helpLabel = Nix
_help/build/make/help.mk: helpLabel = Help
_help/%:                  helpLabel = $*

# Internal target
$(helpTargets): _help/%:
	printf "$(formatHelpLabel)\n" "$(helpLabel)"
	$(cmdAwk) -F '$(helpSeparator)' '$(helpPattern) $(helpAction)' $*
