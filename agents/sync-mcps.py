#!/usr/bin/env python3
"""Register the servers in mcp.json with Claude Code and Codex.

Usage: sync-mcps.py <platform>     (macos, omarchy or linux)

Goes through each agent's own CLI, so the rest of its config is untouched.
Servers that are not in mcp.json are left alone. Works on Python 3.9 (macOS).
"""
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
KNOWN_KEYS = {"platforms", "agents", "command", "args", "url"}


def run(*cmd):
    return subprocess.run(cmd, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                          universal_newlines=True)


def claude_current(name):
    try:
        with open(os.path.expanduser("~/.claude.json")) as f:
            server = json.load(f).get("mcpServers", {}).get(name)
    except FileNotFoundError:
        return None
    if server is None:
        return None
    return server.get("url") or [server.get("command")] + server.get("args", [])


def codex_current(name):
    result = run("codex", "mcp", "get", name, "--json")
    if result.returncode != 0:
        return None
    transport = json.loads(result.stdout).get("transport", {})
    return transport.get("url") or [transport.get("command")] + (transport.get("args") or [])


def claude_add(name, wanted):
    if isinstance(wanted, str):
        spec = {"type": "http", "url": wanted}
    else:
        spec = {"type": "stdio", "command": wanted[0], "args": wanted[1:]}
    return run("claude", "mcp", "add-json", "--scope", "user", name, json.dumps(spec))


def codex_add(name, wanted):
    if isinstance(wanted, str):
        # Not captured: this may start an interactive OAuth login.
        return subprocess.run(["codex", "mcp", "add", name, "--url", wanted])
    return run("codex", "mcp", "add", name, "--", *wanted)


AGENTS = {
    "claude": (claude_current, claude_add, ["claude", "mcp", "remove", "--scope", "user"]),
    "codex": (codex_current, codex_add, ["codex", "mcp", "remove"]),
}


def main():
    platform = sys.argv[1]
    with open(os.path.join(HERE, "mcp.json")) as f:
        servers = json.load(f)

    failed = False
    for name, server in servers.items():
        unknown = set(server) - KNOWN_KEYS
        if unknown:
            sys.exit("mcp.json: %s has unsupported keys: %s" % (name, ", ".join(sorted(unknown))))
        if platform not in server.get("platforms", [platform]):
            print("  skip  mcp %s (not for %s)" % (name, platform))
            continue

        if "url" in server:
            wanted = server["url"]
        else:
            wanted = [os.path.expandvars(part) for part in [server["command"]] + server.get("args", [])]

        for agent in server.get("agents", list(AGENTS)):
            current, add, remove = AGENTS[agent]
            if not shutil.which(agent):
                print("  skip  mcp %s (%s is not installed)" % (name, agent))
                continue
            existing = current(name)
            if existing == wanted:
                print("  ok    mcp %s (%s)" % (name, agent))
                continue
            if existing is not None:
                run(*remove, name)
            result = add(name, wanted)
            if result.returncode == 0:
                print("  added mcp %s (%s)" % (name, agent))
            else:
                failed = True
                print("  FAIL  mcp %s (%s): %s" % (name, agent, (result.stderr or "").strip()))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
