#!/usr/bin/env bash
#MISE description="Lint the project"

TARGET_DIR="${1:-.}"

swiftformat "$TARGET_DIR" --lint --config .swiftformat && swiftlint "$TARGET_DIR" --strict --config .swiftlint.yml
