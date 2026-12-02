.PHONY: test lint dry-run

test:
	bats tests/install_rollback.bats

lint:
	shellcheck install.sh scripts/*.sh
	@if command -v shellcheck >/dev/null 2>&1; then shellcheck -S warning tests/*.bats; fi

dry-run:
	bash install.sh --skip-plugins --dry-run
