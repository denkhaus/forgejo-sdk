# Secrets module — betterleaks scans. betterleaks is mise-managed here (the
# SDK has no go.mod tool directive), resolved through mise in the hook.
#
# Module recipes run with cwd = this module's directory (just/); each recipe
# `cd`s to justfile_directory() first. See the root justfile header for the
# recipe-doc convention.

ROOT := justfile_directory()

# --validation=false makes the no-network guarantee explicit: even if a future
# betterleaks release flips the default, this scan never sends secrets to live
# APIs.
#
# Scan staged changes for secrets (pre-commit hook).
default:
    @cd {{ ROOT }} && mise exec -- betterleaks git --staged --validation=false --redact --verbose --no-banner
