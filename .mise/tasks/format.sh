#!/usr/bin/env bash
#MISE description="Format the project"

TARGET_DIR="${1:-.}"

swiftformat "$TARGET_DIR" --config .swiftformat
