	GO ?= go

# The SDK is self-contained: the parent dev workspace (~/dev/gomodules/go.work)
# must not influence resolution — the workspace no longer carries this module
# (the go.work `use` entry was removed when forgejo-cli moved to the published
# fork tag), so plain go commands inside the workspace fail at setup.
export GOWORK := off

WORK_DIR   := $(shell pwd)

FORGEJO_SDK_TEST_URL ?= http://localhost:3000
FORGEJO_SDK_TEST_USERNAME ?= test01
FORGEJO_SDK_TEST_PASSWORD ?= test01

PACKAGE := github.com/denkhaus/forgejo-sdk/forgejo/v2

GOFUMPT_PACKAGE ?= mvdan.cc/gofumpt@v0.7.0
GOLANGCI_LINT_PACKAGE ?= github.com/golangci/golangci-lint/cmd/golangci-lint@v1.63.4

FORGEJO_VERSION := 17.0.2
FORGEJO_DL := https://codeberg.org/forgejo/forgejo/releases/download/v$(FORGEJO_VERSION)/forgejo-$(FORGEJO_VERSION)-
UNAME_S := $(shell uname -s)
ifeq ($(UNAME_S),Linux)
  FORGEJO_DL := $(FORGEJO_DL)linux-

  UNAME_P := $(shell uname -p)
  ifeq ($(UNAME_P),unknown)
   FORGEJO_DL := $(FORGEJO_DL)amd64
  endif
  ifeq ($(UNAME_P),x86_64)
   FORGEJO_DL := $(FORGEJO_DL)amd64
  endif
  ifeq ($(UNAME_P),aarch64)
   FORGEJO_DL := $(FORGEJO_DL)arm64
  endif
  ifneq ($(filter %86,$(UNAME_P)),)
   FORGEJO_DL := $(FORGEJO_DL)386
  endif
  ifneq ($(filter arm%,$(UNAME_P)),)
    FORGEJO_DL := $(FORGEJO_DL)arm-5
  endif
endif
ifeq ($(UNAME_S),Darwin)
  FORGEJO_DL := $(FORGEJO_DL)darwin-10.12-amd64
endif

.PHONY: all
all: clean test build

.PHONY: help
help:
	@echo "Make Routines:"
	@echo " - \"\"              run \"make clean test build\""
	@echo " - build             build sdk"
	@echo " - clean             clean"
	@echo " - fmt               format the code"
	@echo " - lint              run golint"
	@echo " - vet               examines Go source code and reports"
	@echo " - test              run unit tests (need a running forgejo)"
	@echo " - test-instance     start a forgejo instance for test"
	@echo " - test-instance-start start a forgejo instance for test in background"
	@echo " - test-instance-stop  stop the forgejo test instance"


.PHONY: clean
clean:
	rm -r -f test test-cache
	cd forgejo && $(GO) clean -i ./...

.PHONY: fmt
fmt:
	find . -name "*.go" -type f | xargs gofmt -s -w; \
	$(GO) run $(GOFUMPT_PACKAGE) -extra -w ./forgejo

.PHONY: vet
vet:
	# Default vet
	cd forgejo && $(GO) vet $(PACKAGE)

.PHONY: ci-lint
ci-lint:
	@cd forgejo/; echo -n "gofumpt ...";\
	diff=$$($(GO) run $(GOFUMPT_PACKAGE) -extra -l .); \
	if [ -n "$$diff" ]; then \
		echo; echo "Not gofumpt-ed"; \
		exit 1; \
	fi; echo " done"; echo -n "golangci-lint ...";\
	$(GO) run $(GOLANGCI_LINT_PACKAGE) run --timeout 5m; \
	if [ $$? -eq 1 ]; then \
		echo; echo "Doesn't pass golangci-lint"; \
		exit 1; \
	fi; echo " done"; \
	cd -; \

.PHONY: test-instance-start
test-instance-start: test-instance-stop
	rm -f -r ${WORK_DIR}/test 2> /dev/null; \
	mkdir -p ${WORK_DIR}/test/conf/ ${WORK_DIR}/test/data/ ${WORK_DIR}/test-cache
	[ -f ${WORK_DIR}/test-cache/forgejo-main ] || { wget --no-verbose ${FORGEJO_DL} -O ${WORK_DIR}/test-cache/forgejo-main; }
	cp ${WORK_DIR}/test-cache/forgejo-main ${WORK_DIR}/test/forgejo-main; \
	chmod +x ${WORK_DIR}/test/forgejo-main; \
	echo "I_AM_BEING_UNSAFE_RUNNING_AS_ROOT = true" > ${WORK_DIR}/test/conf/app.ini; \
	echo "[security]" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "INTERNAL_TOKEN = eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJuYmYiOjE1NTg4MzY4ODB9.LoKQyK5TN_0kMJFVHWUW0uDAyoGjDP6Mkup4ps2VJN4" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "INSTALL_LOCK   = true" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "SECRET_KEY     = 2crAW4UANgvLipDS6U5obRcFosjSJHQANll6MNfX7P0G3se3fKcCwwK3szPyGcbo" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "PASSWORD_COMPLEXITY = off" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "[database]" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "DB_TYPE = sqlite3" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "[repository]" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "ROOT = ${WORK_DIR}/test/data/" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "[server]" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "ROOT_URL = ${FORGEJO_SDK_TEST_URL}" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "DISABLE_SSH = true" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "[quota]" >> ${WORK_DIR}/test/conf/app.ini; \
	echo "ENABLED = true" >> ${WORK_DIR}/test/conf/app.ini; \
	${WORK_DIR}/test/forgejo-main migrate -c ${WORK_DIR}/test/conf/app.ini; \
	${WORK_DIR}/test/forgejo-main admin user create --username=${FORGEJO_SDK_TEST_USERNAME} --password=${FORGEJO_SDK_TEST_PASSWORD} --email=test01@forgejo.org --admin=true --must-change-password=false --access-token -c ${WORK_DIR}/test/conf/app.ini; \
	${WORK_DIR}/test/forgejo-main web -c ${WORK_DIR}/test/conf/app.ini & \
	echo $$! > ${WORK_DIR}/test/forgejo.pid

.PHONY: test-instance-stop
test-instance-stop:
	@if [ -f ${WORK_DIR}/test/forgejo.pid ]; then \
		kill `cat ${WORK_DIR}/test/forgejo.pid` 2>/dev/null || true; \
		rm -f ${WORK_DIR}/test/forgejo.pid; \
	fi

.PHONY: test
test: 
	@export FORGEJO_SDK_TEST_URL=${FORGEJO_SDK_TEST_URL}; export FORGEJO_SDK_TEST_USERNAME=${FORGEJO_SDK_TEST_USERNAME}; export FORGEJO_SDK_TEST_PASSWORD=${FORGEJO_SDK_TEST_PASSWORD}; \
	$(MAKE) test-instance-stop; \
	$(MAKE) test-instance-start; \
	for i in $$(seq 1 30); do \
		if curl --noproxy "*" -s "${FORGEJO_SDK_TEST_URL}/api/v1/version" > /dev/null 2>&1; then \
			break; \
		fi; \
		sleep 1; \
	done; \
	cd forgejo && $(GO) test -race -cover -coverprofile coverage.out; \
	TEST_RES=$$?; \
	cd .. && $(MAKE) test-instance-stop; \
	exit $$TEST_RES

.PHONY: bench
bench:
	cd forgejo && $(GO) test -run=XXXXXX -benchtime=10s -bench=. || exit 1

.PHONY: build
build:
	cd forgejo && $(GO) build

.PHONY: swagger-install swagger-generate swagger

swagger-install:
	go install github.com/go-swagger/go-swagger/cmd/swagger@latest

swagger-generate:
	swagger generate model -t ./forgejo -f swagger.v1.json

swagger: swagger-install swagger-generate
