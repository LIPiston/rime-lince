.DEFAULT_GOAL := default

.PHONY: default lint lint-yaml lint-lua

default:
	@:

lint:
	bash lint/run.sh all

lint-yaml:
	bash lint/run.sh yaml-lint

lint-lua:
	bash lint/run.sh lua-lint
