NVIM_BIN ?= nvim

.PHONY: test lint

test:
	$(NVIM_BIN) --headless -u tests/minimal_init.lua -l tests/run.lua

lint:
	@for f in $$(find lua plugin ftplugin tests -name '*.lua' | sort); do QF_FILE="$$f" $(NVIM_BIN) --headless -u NONE +'lua assert(loadfile(os.getenv("QF_FILE")))' +qa || exit 1; done
	@echo "syntax ok"
