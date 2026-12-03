# Swagger module — regenerate the API models from the Forgejo OpenAPI
# definition (swagger.v1.json, gitignored; downloaded from the running
# Forgejo instance — see docs in V1x_UPGRADE*.md).
#
# Module recipes run with cwd = this module's directory (just/); each recipe
# `cd`s to justfile_directory() first. See the root justfile header for the
# recipe-doc convention.

ROOT := justfile_directory()

# Install go-swagger (go install @latest) and regenerate forgejo/models.
default: install generate

# Install the go-swagger CLI into GOBIN.
install:
    @cd {{ ROOT }} && go install github.com/go-swagger/go-swagger/cmd/swagger@latest

# Regenerate forgejo/models from swagger.v1.json.
generate:
    @cd {{ ROOT }} && swagger generate model -t ./forgejo -f swagger.v1.json
