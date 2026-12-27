#!/usr/bin/env python3
"""Regression tests for rclone-config command outcomes."""
import contextlib
import importlib.machinery
import importlib.util
import io
import os
import sys

sys.dont_write_bytecode = True
PLUGIN_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
loader = importlib.machinery.SourceFileLoader("rclone_config_tested", os.path.join(PLUGIN_DIR, "rclone-config"))
spec = importlib.util.spec_from_loader(loader.name, loader)
assert spec is not None
module = importlib.util.module_from_spec(spec)
loader.exec_module(module)

checks = 0
failures = 0

def eq(actual, expected, label):
    global checks, failures
    checks += 1
    if actual != expected:
        failures += 1
        print("  FAIL %s\n       expected %r\n       got      %r" % (label, expected, actual))

calls = []
def failing_delete(method, params, timeout=module.rcclient.DEFAULT_TIMEOUT, env=None):
    calls.append((method, params))
    if method == "config/delete":
        return None, "permission denied"
    if method == "config/oauthstatus":
        return {"status": "running"}, ""
    return {}, ""

original = module.rcclient.call
module.rcclient.call = failing_delete
try:
    stdout = io.StringIO()
    stderr = io.StringIO()
    with contextlib.redirect_stdout(stdout), contextlib.redirect_stderr(stderr):
        result = module.main(["rclone-config", "abort", "partial"])
finally:
    module.rcclient.call = original

eq(result, 1, "abort fails when the partial remote cannot be deleted")
eq("permission denied" in stderr.getvalue(), True, "abort reports the delete failure")
eq([method for method, _ in calls], ["config/oauthstatus", "config/oauthstop", "config/delete"],
   "abort still stops stale OAuth before deleting the partial remote")

# A refusal happens before this flow creates anything. In particular, the
# already-exists guard protects a real remote; asking QML to clean up that
# refusal would delete the very remote the guard was meant to preserve.
stdout = io.StringIO()
with contextlib.redirect_stdout(stdout):
    module.fail("remote precious already exists")
refusal = __import__("json").loads(stdout.getvalue())
eq(refusal.get("cleanup"), False,
   "a refused start explicitly says there is no partial remote to delete")

# Once config/create has been attempted, even an error may leave the named
# remote in rclone's in-memory config. Tell ConfigFlow it owns cleanup.
original_names = module.existing_remote_names
original_config_call = module.config_call
original_stdin_json = module.stdin_json
module.existing_remote_names = lambda: (set(), "")
module.config_call = lambda *args, **kwargs: (None, "create exploded")
module.stdin_json = lambda: {}
try:
    stdout = io.StringIO()
    with contextlib.redirect_stdout(stdout):
        result = module.main(["rclone-config", "start", "partial", "drive"])
finally:
    module.existing_remote_names = original_names
    module.config_call = original_config_call
    module.stdin_json = original_stdin_json
created_failure = __import__("json").loads(stdout.getvalue())
eq(result, 0, "a failed create is returned as a protocol outcome")
eq(created_failure.get("cleanup"), True,
   "a failed start requests cleanup after config/create was attempted")

# A create can succeed and a later automatic config/update can fail while
# advancing through no-question states; that is still owned by this new flow.
update_calls = []
def fail_after_create(method, *args, **kwargs):
    update_calls.append(method)
    if method == "config/create":
        return {"State": "continue-without-question"}, ""
    return None, "update exploded"

module.existing_remote_names = lambda: (set(), "")
module.config_call = fail_after_create
module.stdin_json = lambda: {}
try:
    stdout = io.StringIO()
    with contextlib.redirect_stdout(stdout):
        module.main(["rclone-config", "start", "partial", "drive"])
finally:
    module.existing_remote_names = original_names
    module.config_call = original_config_call
    module.stdin_json = original_stdin_json
updated_failure = __import__("json").loads(stdout.getvalue())
eq(update_calls, ["config/create", "config/update"],
   "start advances the state machine before surfacing an update failure")
eq(updated_failure.get("cleanup"), True,
   "a failed automatic config/update requests cleanup")

# The user-answer path is another config/update after this setup flow has
# created the remote, so its protocol failure must carry the same ownership.
module.config_call = lambda *args, **kwargs: (None, "answer exploded")
module.stdin_json = lambda: {"result": "chosen"}
try:
    stdout = io.StringIO()
    with contextlib.redirect_stdout(stdout):
        module.main(["rclone-config", "next", "partial", "opaque-state"])
finally:
    module.config_call = original_config_call
    module.stdin_json = original_stdin_json
answer_failure = __import__("json").loads(stdout.getvalue())
eq(answer_failure.get("cleanup"), True,
   "a failed answer config/update requests cleanup")

# connect also owns the name as soon as it attempts config/create.
module.existing_remote_names = lambda: (set(), "")
module.config_call = lambda *args, **kwargs: (None, "connect create exploded")
module.stdin_json = lambda: {}
try:
    stdout = io.StringIO()
    with contextlib.redirect_stdout(stdout):
        module.main(["rclone-config", "connect", "partial", "drive"])
finally:
    module.existing_remote_names = original_names
    module.config_call = original_config_call
    module.stdin_json = original_stdin_json
connect_create_failure = __import__("json").loads(stdout.getvalue())
eq(connect_create_failure.get("cleanup"), True,
   "a failed connect config/create requests cleanup")

# connect can create successfully and then fail while accepting a default.
connect_calls = []
def fail_connect_update(method, *args, **kwargs):
    connect_calls.append(method)
    if method == "config/create":
        return {"State": "connect-state"}, ""
    return None, "connect update exploded"

module.existing_remote_names = lambda: (set(), "")
module.config_call = fail_connect_update
module.stdin_json = lambda: {}
try:
    stdout = io.StringIO()
    with contextlib.redirect_stdout(stdout):
        module.main(["rclone-config", "connect", "partial", "drive"])
finally:
    module.existing_remote_names = original_names
    module.config_call = original_config_call
    module.stdin_json = original_stdin_json
connect_update_failure = __import__("json").loads(stdout.getvalue())
eq(connect_calls, ["config/create", "config/update"],
   "connect reaches config/update before surfacing its failure")
eq(connect_update_failure.get("cleanup"), True,
   "a failed connect config/update requests cleanup")

# Exhausting connect's bounded state-machine walk is also post-create; using the
# generic pre-ownership refusal here would strand its partial remote.
connect_steps = []
def never_finishes(method, *args, **kwargs):
    connect_steps.append(method)
    return {"State": "still-going"}, ""

module.existing_remote_names = lambda: (set(), "")
module.config_call = never_finishes
module.stdin_json = lambda: {}
try:
    stdout = io.StringIO()
    with contextlib.redirect_stdout(stdout):
        module.main(["rclone-config", "connect", "partial", "drive"])
finally:
    module.existing_remote_names = original_names
    module.config_call = original_config_call
    module.stdin_json = original_stdin_json
exhausted = __import__("json").loads(stdout.getvalue())
eq(len(connect_steps), 13,
   "connect attempts one create and twelve bounded update steps")
eq(exhausted.get("cleanup"), True,
   "connect step exhaustion requests cleanup")

print()
print("  %d checks passed" % checks if not failures else "  %d of %d checks FAILED" % (failures, checks))
sys.exit(1 if failures else 0)
