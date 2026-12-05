#!/bin/sh
set -eu
# Reproduce an executor that materializes files instead of following local
# symlinks to the original py_binary launcher.
entry="$1"
shift
case "$entry" in
    "$TEST_SRCDIR"/*) relative="${entry#"$TEST_SRCDIR"/}" ;;
    *) relative="$TEST_WORKSPACE/${entry#./}" ;;
esac
staged="$TEST_TMPDIR/materialized/$relative"
package="$TEST_TMPDIR/materialized/$TEST_WORKSPACE/tests/stdlib_shadow"
mkdir -p "$(dirname "$staged")" "$package"
cp "$entry" "$staged"
cp "$TEST_SRCDIR/$TEST_WORKSPACE/tests/stdlib_shadow/subprocess.py" "$package/"
export RUNFILES_DIR="$TEST_SRCDIR"
exec "$staged" "$@"
