#!/usr/bin/env python3
"""Reopen apps, window layouts and agent sessions after a restart or crash.

  watch            save the session as it changes, and restore it first when
                   Hyprland is new (run by session-restore.service)
  browser          start the default browser, with its windows if any were open
                   (run by omarchy-browser-prewarm.service, see browser.conf)
  status           list what would be reopened
  restore [file]   reopen a saved session now, on top of what is open

Everything is kept in ~/.local/state/session-restore, never in the dotfiles.
"""

import glob
import json
import os
import re
import select
import shlex
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path

HOME = str(Path.home())
HERE = Path(__file__).resolve().parent
STATE = Path(os.environ.get("XDG_STATE_HOME") or f"{HOME}/.local/state") / "session-restore"
CONFIG = os.environ.get("XDG_CONFIG_HOME") or f"{HOME}/.config"
SESSION = STATE / "session.json"
HISTORY = STATE / "history"
BINDINGS = STATE / "terminals.json"
INSTANCE = STATE / "instance"
ATTEMPTS = STATE / "attempts"
NEOVIM = STATE / "nvim"

# Closed windows are forgotten only after this long, because logging out closes
# every window shortly before the session ends.
FORGET_AFTER = 10
MAX_ATTEMPTS = 3

TERMINALS = {"ghostty", "foot", "alacritty", "kitty"}
SHELLS = {"bash", "zsh", "fish", "sh", "dash"}
IGNORED = re.compile(
    r"aquamarine|org\.omarchy\.screensaver|xdg-desktop-portal.*|hyprland-share-picker|gcr-prompter|pinentry.*|.*polkit.*"
)
# Window class: (command, folder in ~/.config)
BROWSERS = {
    "google-chrome": ("google-chrome-stable", "google-chrome"),
    "chromium": ("chromium", "chromium"),
    "brave-browser": ("brave", "BraveSoftware/Brave-Browser"),
}
WEB_APP = re.compile(r"(?:chrome|chromium|brave|msedge)-(.+)-(Default|Profile_\d+)")

# Programs that are safe to start again with the same arguments. Anything else
# running in a terminal is left out, and its shell reopens in the same folder.
RERUN = {"vim", "btop", "htop", "lazygit", "lazydocker", "yazi", "herdr"}
# Options worth keeping when a session is resumed: name -> takes a value.
CLAUDE_OPTIONS = {
    "--dangerously-skip-permissions": False, "--allow-dangerously-skip-permissions": False,
    "--permission-mode": True, "--model": True, "--effort": True, "--chrome": False,
}
CODEX_OPTIONS = {
    "--yolo": False, "--dangerously-bypass-approvals-and-sandbox": False, "--approve-for-me": False,
    "--full-auto": False, "--search": False, "-m": True, "--model": True, "-p": True, "--profile": True,
    "-s": True, "--sandbox": True, "-a": True, "--ask-for-approval": True,
}


def log(*words):
    print(*words, flush=True)


def write(path, text):
    """Replace a file in one step, so that a crash can't leave half of it."""
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    temporary = path.with_name(path.name + ".new")
    with open(temporary, "w") as file:
        file.write(text)
        file.flush()
        os.fsync(file.fileno())
    os.replace(temporary, path)


def load(path, default=None):
    try:
        return json.loads(Path(path).read_text())
    except (OSError, ValueError):
        return default


def run(*command):
    return subprocess.run(command, capture_output=True, text=True).stdout.strip()


# Hyprland

class Gone(Exception):
    """Hyprland is not answering."""


def hypr(what):
    try:
        done = subprocess.run(["hyprctl", "-j", what], capture_output=True, text=True, timeout=10)
        return json.loads(done.stdout)
    except (ValueError, OSError, subprocess.TimeoutExpired) as error:
        raise Gone(what) from error


def dispatch(*calls):
    code = "; ".join(f"hl.dispatch(hl.dsp.{call})" for call in calls)
    answer = run("hyprctl", "eval", code)
    if answer != "ok":
        log("hyprctl:", answer, "for", code)
    return answer == "ok"


def lua(text):
    return json.dumps(str(text), ensure_ascii=False)


def by_address(address):
    return f"window = {lua('address:' + address)}"


# Processes

def stat(pid):
    """parent, process group, session, terminal, terminal's foreground group, start time"""
    try:
        fields = Path(f"/proc/{pid}/stat").read_text().rpartition(")")[2].split()
    except OSError:
        return None
    return [int(fields[i]) for i in (1, 2, 3, 4, 5, 19)]


def name(pid):
    try:
        return Path(f"/proc/{pid}/comm").read_text().strip()
    except OSError:
        return ""


def argv(pid):
    try:
        return Path(f"/proc/{pid}/cmdline").read_bytes().decode(errors="replace").rstrip("\0").split("\0")
    except OSError:
        return [""]


def cwd(pid):
    try:
        return os.readlink(f"/proc/{pid}/cwd")
    except OSError:
        return HOME


def environment(pid, key):
    try:
        for item in Path(f"/proc/{pid}/environ").read_bytes().decode(errors="replace").split("\0"):
            if item.startswith(key + "="):
                return item[len(key) + 1:]
    except OSError:
        pass
    return ""


family = {}


def scan():
    """Look up every process's children, once for each time the session is captured."""
    family.clear()
    for entry in os.listdir("/proc"):
        if entry.isdigit() and (info := stat(entry)):
            family.setdefault(info[0], []).append(int(entry))


def children(pid):
    return sorted(family.get(pid, []))


def is_interactive_shell(pid):
    words = argv(pid)
    if os.path.basename(words[0]).lstrip("-") not in SHELLS:
        return False
    words = words[1:]
    while words:
        word = words.pop(0)
        if word in ("--rcfile", "--init-file"):
            words = words[1:]
        elif not word.startswith("-") or re.fullmatch(r"-\w*c\w*", word):
            return False
    return True


# What runs in a terminal, as a command that brings it back

def kept_options(words, options):
    kept = []
    for i, word in enumerate(words):
        if word == "--":
            break
        option, equals, _ = word.partition("=")
        if option not in options:
            continue
        if not options[option] or equals:
            kept.append(word)
        elif i + 1 < len(words):
            kept += [word, words[i + 1]]
    return kept


def with_home(pid, variable, default, words):
    """Agent accounts other than the main one keep their sessions in another folder."""
    home = environment(pid, variable)
    command = shlex.join(words)
    return f"{variable}={shlex.quote(home)} {command}" if home and home != default else command


def claude(pid, words):
    home = environment(pid, "CLAUDE_CONFIG_DIR") or f"{HOME}/.claude"
    session = load(f"{home}/sessions/{pid}.json", {})
    if session.get("kind", "interactive") != "interactive" or {"-p", "--print"} & set(words):
        return None
    again = ["claude", *kept_options(words[1:], CLAUDE_OPTIONS)]
    identifier = session.get("sessionId")
    # A session without messages has no transcript yet and can't be resumed.
    if identifier and glob.glob(f"{home}/projects/*/{identifier}.jsonl"):
        again += ["--resume", identifier]
    return session.get("cwd"), with_home(pid, "CLAUDE_CONFIG_DIR", f"{HOME}/.claude", again)


def codex_session(pid):
    """The session whose transcript this process, or one it started, has open."""
    newest = None
    queue = [pid]
    while queue:
        process = queue.pop()
        queue += children(process)
        for link in glob.glob(f"/proc/{process}/fd/*"):
            try:
                path = os.readlink(link)
                if not re.search(r"/rollout-[^/]*\.jsonl$", path):
                    continue
                with open(path) as file:
                    meta = json.loads(file.readline())["payload"]
            except (OSError, ValueError, KeyError):
                continue
            # Subagents have transcripts of their own, with an object as source.
            if isinstance(meta.get("source"), str) and (newest is None or meta["id"] > newest):
                newest = meta["id"]
    return newest


def codex(pid, words):
    if {"exec", "e", "app-server", "mcp-server", "review"} & set(words[1:]):
        return None
    again = ["codex", *kept_options(words[1:], CODEX_OPTIONS)]
    identifier = codex_session(pid)
    if identifier:
        again += ["resume", identifier]
    return None, with_home(pid, "CODEX_HOME", f"{HOME}/.codex", again)


def ssh(words):
    """Only a plain login; a remote command might not be safe to run twice."""
    rest = words[1:]
    hosts = 0
    while rest:
        word = rest.pop(0)
        if not word.startswith("-"):
            hosts += 1
        elif len(word) == 2 and word[1] in "BbcDEeFIiJLlmOoPpQRSWw":
            rest = rest[1:]
    return shlex.join(words) if hosts == 1 else None


def nvim(pid, words):
    """Neovim keeps a record of what it has open: ../nvim/plugin/session-restore.lua"""
    words = words[1:]
    ours = len(words) == 2 and words[0] == "-S" and words[1].startswith(f"{NEOVIM}/")
    if ours or not any(word.startswith(("-", "+")) for word in words):
        boot = Path("/proc/sys/kernel/random/boot_id").read_text()[:8]
        # The one in the terminal is only the screen of another one.
        for process in (*children(pid), pid):
            info = stat(process)
            record = NEOVIM / f"{boot}-{process}-{info[5]}.vim" if info else None
            if record and record.exists():
                return shlex.join(["nvim", "-S", str(record)])
    return shlex.join(["nvim", *words])


def forget_neovim():
    """Delete old records that no saved session mentions."""
    mentioned = "".join(path.read_text() for path in (SESSION, *HISTORY.glob("*.json")) if path.exists())
    for record in NEOVIM.glob("*.vim*"):
        if record.name not in mentioned and time.time() - record.stat().st_mtime > 7 * 86400:
            record.unlink()


def command_of(pid):
    """(folder or None, command) for a program worth bringing back, else None."""
    words = argv(pid)
    program = os.path.basename(words[0])
    if program == "claude":
        return claude(pid, words)
    if program == "codex":
        return codex(pid, words)
    # These have no way to tell which session a process has open.
    if program == "grok":
        return None, "grok --continue"
    if program == "agy":
        return None, "agy --continue"
    if program == "muse":
        return None, "muse resume --last"
    if program == "nvim":
        return None, nvim(pid, words)
    if program in RERUN:
        return None, shlex.join([program, *words[1:]])
    if program == "ssh":
        command = ssh(words)
        return (None, command) if command else None
    if program.startswith("tmux"):
        for line in run("tmux", "list-clients", "-F", "#{client_pid} #{session_name}").splitlines():
            client, _, session = line.partition(" ")
            if client == str(pid):
                return None, shlex.join(["tmux", "new-session", "-A", "-s", session])
    return None


def terminal_tab(root):
    """What to reopen for one shell or program that a terminal started."""
    info = stat(root)
    if not info:
        return None
    found = None
    queue = [root]
    while queue and not found:
        process = queue.pop(0)
        details = stat(process)
        # Only what is in the foreground, not background or suspended jobs.
        if details and details[3] == info[3] and details[1] == details[4]:
            found = command_of(process)
        queue += children(process)
    shell = is_interactive_shell(root)
    if not shell and not found:
        return None
    folder, command = found or (None, "")
    return {"dir": folder or cwd(root), "command": command, "exit": not shell}


class Terminals:
    """Which shells belong to which window. Ghostty runs every window in one
    process and doesn't say, so new shells are paired with new windows as they
    appear; a shell without a new window is a tab or split of the focused one."""

    def __init__(self):
        saved = load(BINDINGS, {})
        self.shells = saved.get("shells", {}) if saved.get("instance") == instance() else {}

    def update(self, windows):
        before = json.dumps(self.shells)
        alive = {window["address"] for window in windows}
        self.shells = {address: [pid for pid in pids if stat(pid)]
                       for address, pids in self.shells.items() if address in alive}
        for terminal in {window["pid"] for window in windows}:
            mine = sorted((w for w in windows if w["pid"] == terminal), key=lambda w: int(w["stableId"], 16))
            taken = {pid for window in mine for pid in self.shells.get(window["address"], [])}
            fresh = [pid for pid in children(terminal)
                     if pid not in taken and (info := stat(pid)) and info[3] and info[2] == pid]
            empty = [window for window in mine if not self.shells.get(window["address"])]
            for pid in fresh:
                if empty:
                    window = self.titled(pid, empty) if len(empty) > 1 else None
                    window = window or empty[0]
                    empty.remove(window)
                else:
                    window = min(mine, key=lambda w: w["focusHistoryID"])
                self.shells.setdefault(window["address"], []).append(pid)
        if json.dumps(self.shells) != before:
            write(BINDINGS, json.dumps({"instance": instance(), "shells": self.shells}))

    @staticmethod
    def titled(shell, windows):
        """The window named after the Claude session in this shell, if there is one."""
        for pid in children(shell):
            session = load(f"{HOME}/.claude/sessions/{pid}.json", {}).get("name")
            matches = [window for window in windows if session and session in window["title"]]
            if len(matches) == 1:
                return matches[0]
        return None


# Apps

def desktop_entries():
    folders = [os.environ.get("XDG_DATA_HOME") or f"{HOME}/.local/share"]
    folders += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    seen = set()
    for folder in folders:
        for path in sorted(glob.glob(f"{folder}/applications/*.desktop")):
            identifier = os.path.basename(path)
            if identifier in seen:
                continue
            seen.add(identifier)
            try:
                main = Path(path).read_text(errors="replace").split("\n[", 1)[0]
            except OSError:
                continue
            yield identifier, dict(re.findall(r"^(Exec|StartupWMClass)=(.*)$", main, re.M))


def web_app_class(url):
    """The part of the window class that Chrome makes from a web app's address."""
    address = re.sub(r"^\w+://", "", re.split(r"[?#]", url)[0])
    host, _, path = address.partition("/")
    return re.sub(r"[^\w.-]", "_", f"{host}_/{path}")


def app_command(window):
    window_class = window["initialClass"] or window["class"]
    web = WEB_APP.fullmatch(window_class)
    if web:
        address, profile = web.groups()
        if re.fullmatch(r"[a-p]{32}", address):
            browser = window_class.split("-", 1)[0].replace("chrome", "google-chrome").replace("brave", "brave-browser")
            program = BROWSERS.get(browser, BROWSERS["google-chrome"])[0]
            return [program, f"--profile-directory={profile.replace('_', ' ')}", f"--app-id={address}"]
        for _, entry in desktop_entries():
            for url in re.findall(r"https?://[^\s\"']+", entry.get("Exec", "")):
                if web_app_class(url) == address:
                    return ["omarchy-launch-webapp", url]
        host, _, path = address.partition("__")
        return ["omarchy-launch-webapp", f"https://{host}/{path.replace('_', '/')}"]

    words = argv(window["pid"])
    folder = cwd(window["pid"])
    runnable = bool(shutil.which(words[0], path=os.environ.get("PATH")))
    if runnable and any(not w.startswith("-") and os.path.isfile(os.path.join(folder, w)) for w in words[1:]):
        return ["env", f"--chdir={folder}", *words]
    wanted = window_class.lower()
    fallback = None
    for identifier, entry in desktop_entries():
        if wanted in (identifier[:-8].lower(), entry.get("StartupWMClass", "").lower()):
            return [identifier]
        program = re.split(r"\s", entry.get("Exec", ""))[0].strip('"')
        if os.path.basename(program).lower() == wanted:
            fallback = fallback or [identifier]
    return fallback or (words if runnable else None)


# Saving

def capture(terminals, previous):
    clients = [c for c in hypr("clients") if c["mapped"] and c["class"] and not IGNORED.fullmatch(c["class"])]
    monitors = {monitor["id"]: monitor for monitor in hypr("monitors")}
    layouts = {workspace["name"]: workspace.get("tiledLayout", "dwindle") for workspace in hypr("workspaces")}
    known = {window["address"]: window for window in (previous or {}).get("windows", [])}
    covered = {client["workspace"]["name"] for client in clients if client["fullscreen"]}
    programs = {client["pid"]: name(client["pid"]) for client in clients}
    scan()
    terminals.update([c for c in clients if programs[c["pid"]] in TERMINALS])

    windows = []
    for client in sorted(clients, key=lambda c: int(c["stableId"], 16)):
        workspace = client["workspace"]
        monitor = monitors.get(client["monitor"])
        if not monitor:
            continue
        old = known.get(client["address"])
        window = {
            "address": client["address"], "class": client["initialClass"] or client["class"],
            "workspace": workspace["name"] if workspace["name"].startswith("special:")
            else str(workspace["id"]) if workspace["id"] > 0 else f"name:{workspace['name']}",
            "layout": layouts.get(workspace["name"], "dwindle"), "monitor": monitor["name"],
            "screen": [monitor["x"], monitor["y"], *logical_size(monitor)],
            "floating": client["floating"], "pinned": client["pinned"], "fullscreen": client["fullscreen"],
            "at": client["at"], "size": client["size"],
            "group": client["grouped"], "hidden": bool(client["grouped"]) and not client["visible"], "focused": client["focusHistoryID"] == 0,
        }
        # A full-screen window hides how its workspace was divided.
        if workspace["name"] in covered and old and old["workspace"] == window["workspace"]:
            window.update(at=old["at"], size=old["size"])
        if programs[client["pid"]] in TERMINALS:
            tabs = [terminal_tab(pid) for pid in terminals.shells.get(client["address"], [])]
            window["tabs"] = [tab for tab in tabs if tab]
            if not window["tabs"]:
                continue
        elif window["class"] in BROWSERS:
            window.update(browser=True, title=client["title"])
        else:
            window["pid"] = client["pid"]
            window["command"] = old["command"] if old and old.get("command") else app_command(client)
            if not window["command"]:
                continue
        windows.append(window)
    return {"windows": windows,
            "visible": {m["name"]: str(m["activeWorkspace"]["id"]) for m in monitors.values()}}


def logical_size(monitor):
    size = [monitor["width"] / monitor["scale"], monitor["height"] / monitor["scale"]]
    return size[::-1] if monitor.get("transform", 0) % 2 else size


def lost(old, new):
    """Whether a window, or a program in a terminal, is no longer there."""
    now = {window["address"]: window for window in new["windows"]}
    for window in old["windows"]:
        current = now.get(window["address"])
        if not current:
            return True
        commands = [tab["command"] for tab in window.get("tabs", []) if tab["command"]]
        if len(commands) > sum(1 for tab in current.get("tabs", []) if tab["command"]):
            return True
    return False


def leaving():
    return bool(run("pgrep", "-f", r"omarchy-system (logout|reboot|firmware|shutdown) --")) \
        or run("systemctl", "is-system-running") == "stopping"


def save_browsers(session):
    """Copy the browser's own record of its tabs, because closing every window
    on the way out empties it."""
    for window_class in {window["class"] for window in session["windows"] if window.get("browser")}:
        folder = BROWSERS[window_class][1]
        for source in glob.glob(f"{CONFIG}/{folder}/*/Sessions"):
            target = STATE / "browsers" / folder / source.split("/")[-2]
            try:
                newest = max((os.stat(path).st_mtime_ns for path in glob.glob(f"{source}/*")), default=0)
                if not newest or (target / "stamp").exists() and (target / "stamp").read_text() == str(newest):
                    continue
                fresh = target.with_name(target.name + ".new")
                shutil.rmtree(fresh, ignore_errors=True)
                shutil.copytree(source, fresh / "Sessions")
                (fresh / "stamp").write_text(str(newest))
                shutil.rmtree(target, ignore_errors=True)
                fresh.rename(target)
            except OSError as error:
                log("could not save browser tabs:", error)


def commit(session):
    write(SESSION, json.dumps(session, indent=1))


def watch():
    STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
    while True:
        restored = None
        if (INSTANCE.read_text() if INSTANCE.exists() else "") != instance():
            wait_for_desktop()
            write(INSTANCE, instance())
            session = load(SESSION)
            if session and session["windows"]:
                restored = restore_safely(session)
        forget_neovim()
        try:
            follow(restored)
        except Gone:
            pass
        log("lost the connection to Hyprland")
        time.sleep(1)
        # A crashed Hyprland is started again within the same login.
        while not next_instance():
            time.sleep(1)


def follow(restored):
    """Save changes until Hyprland stops."""
    events = socket.socket(socket.AF_UNIX)
    try:
        events.connect(f"{os.environ['XDG_RUNTIME_DIR']}/hypr/{instance()}/.socket2.sock")
    except OSError as error:
        raise Gone("events") from error
    started = time.time()
    terminals = Terminals()
    saved = load(SESSION) or {"windows": [], "visible": {}}
    # Addresses mean nothing in a new Hyprland, so nothing carries over.
    current = {window["address"] for window in hypr("clients")}
    first = not any(window["address"] in current for window in saved["windows"])
    lost_at = None
    due = 0
    while True:
        # Everything is looked at every few seconds, and window changes right away.
        while (wait := due - time.time()) > 0:
            if select.select([events], [], [], wait)[0]:
                received = events.recv(1 << 16)
                if not received:
                    return
                if re.search(rb"^(openwindow|closewindow|movewindow|changefloating|fullscreen|togglegroup)", received, re.M):
                    due = min(due, time.time() + 0.7)
        due = time.time() + 5
        if ATTEMPTS.exists() and time.time() - started > 120:
            ATTEMPTS.unlink()
        session = capture(terminals, restored if first else saved)
        if not first and lost(saved, session):
            lost_at = lost_at or time.time()
            if time.time() - lost_at < FORGET_AFTER or leaving():
                continue
        lost_at = None
        if session != saved:
            commit(session)
            saved = session
        first = False
        save_browsers(session)


# Restoring

def instance():
    return os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")


def next_instance():
    """Switch to the Hyprland that replaced a crashed one, if it is there. One
    that runs in a window, like the agents' desktop, is not it."""
    try:
        found = json.loads(run("hyprctl", "instances", "-j"))
    except ValueError:
        return False
    if any(candidate["instance"] == instance() and stat(candidate["pid"]) for candidate in found):
        return True  # still the same one, which only closed the connection
    for candidate in found:
        info = stat(candidate["pid"])
        if info and candidate["instance"] != instance() and name(info[0]) == "start-hyprland":
            os.environ["HYPRLAND_INSTANCE_SIGNATURE"] = candidate["instance"]
            os.environ["WAYLAND_DISPLAY"] = candidate["wl_socket"]
            run("systemctl", "--user", "import-environment", "HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY")
            log("new Hyprland", candidate["instance"])
            return True
    return False


def wait_for_desktop():
    """Until the bar is up: windows are laid out around it. After a crash,
    Hyprland first asks whether to load the config, which can take a while."""
    deadline = time.time() + 20  # the bar can be turned off
    while "omarchy-bar" not in run("hyprctl", "layers"):
        try:
            mine = [i["pid"] for i in json.loads(run("hyprctl", "instances", "-j")) if i["instance"] == instance()]
        except ValueError:
            return
        if not mine or time.time() > deadline and "--safe-mode" not in argv(mine[0]):
            return
        time.sleep(0.5)


def notify(title, text):
    subprocess.run(["omarchy-notification-send", title, text], capture_output=True)


def restore_safely(session):
    """Give up after a few tries, in case one of the apps is what crashes."""
    attempts = int(ATTEMPTS.read_text()) if ATTEMPTS.exists() else 0
    HISTORY.mkdir(exist_ok=True, mode=0o700)
    shutil.copy(SESSION, HISTORY / time.strftime("%Y-%m-%d-%H%M%S.json"))
    for old in sorted(HISTORY.glob("*.json"))[:-10]:
        old.unlink()
    if attempts >= MAX_ATTEMPTS:
        log("not restoring: the last", attempts, "tries were each cut short")
        ATTEMPTS.unlink()
        SESSION.unlink()
        notify("Session not restored", f"It kept crashing. The session is saved in {HISTORY}")
        return None
    write(ATTEMPTS, str(attempts + 1))
    try:
        return Restore(session, login=True).run()
    except Gone:
        raise
    except Exception as error:  # still go on to save the new session
        log("restore failed:", repr(error))
        notify("Session restore failed", "See journalctl --user -u session-restore")
    return None


def start(*command):
    subprocess.Popen(["uwsm-app", "--", *command], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True, cwd=HOME)


class Restore:
    def __init__(self, session, login=False):
        self.windows = []
        for saved in session["windows"]:
            if "tabs" not in saved:
                self.windows.append(dict(saved))
                continue
            # A terminal's tabs and splits come back as windows side by side.
            count = len(saved["tabs"])
            for i, tab in enumerate(saved["tabs"]):
                window = {**saved, "tab": tab}
                if count > 1 and not saved["floating"]:
                    width = saved["size"][0] / count
                    window["at"] = [saved["at"][0] + i * width, saved["at"][1]]
                    window["size"] = [width - 4, saved["size"][1]]
                if i:
                    window.update(address=f"{saved['address']}+{i}", group=[], fullscreen=0, focused=False)
                self.windows.append(window)
        self.visible = session["visible"]
        # At login, a browser that is already open is the one to put in place.
        self.used = set() if login else {client["address"] for client in hypr("clients")}

    def run(self):
        log("restoring", len(self.windows), "windows")
        self.open_browsers()
        self.open_terminals()
        self.open_apps()
        workspaces = []
        for window in self.windows:
            if window.get("live") and window["workspace"] not in workspaces:
                workspaces.append(window["workspace"])
        for workspace in workspaces:
            self.arrange([w for w in self.windows if w.get("live") and w["workspace"] == workspace])
        self.show_workspaces()
        missing = [window["class"] for window in self.windows if not window.get("live")]
        if missing:
            log("did not reopen:", *missing)
            notify("Some windows did not reopen", ", ".join(sorted(set(missing))))
        log("restored")
        # Where windows were, for those that a full-screen window now covers.
        return {"windows": [{**w, "address": w["live"]} for w in self.windows if w.get("live")]}

    def new_clients(self):
        return [client for client in hypr("clients") if client["address"] not in self.used]

    def claim(self, window, client):
        window["live"] = client["address"]
        self.used.add(client["address"])

    def open_browsers(self):
        """The default browser is opened by omarchy-browser-prewarm.service."""
        wanted = [window for window in self.windows if window.get("browser")]
        web_apps = any(WEB_APP.fullmatch(window["class"]) for window in self.windows)
        if not wanted and not web_apps:
            return
        default = run("omarchy-cmd-default-browser").removesuffix(".desktop")
        for window_class in {window["class"] for window in wanted} - {default}:
            start("python3", str(HERE / "session-restore.py"), "browser", window_class)
        if default in BROWSERS:
            unit = "omarchy-browser-prewarm.service"
            deadline = time.time() + 10
            while run("systemctl", "--user", "is-active", unit) != "active" and time.time() < deadline:
                time.sleep(0.5)
            if run("systemctl", "--user", "is-active", unit) != "active":
                if subprocess.run(["systemctl", "--user", "start", unit], capture_output=True).returncode:
                    start("python3", str(HERE / "session-restore.py"), "browser", default)

    def match_browsers(self):
        wanted = [window for window in self.windows if window.get("browser")]
        deadline = time.time() + 25
        while wanted and time.time() < deadline:
            if len([c for c in self.new_clients() if c["class"] in BROWSERS]) >= len(wanted):
                break
            time.sleep(0.5)
        if wanted:
            time.sleep(2)  # titles arrive a little later
        for exact in (True, False):
            for window in wanted:
                for client in self.new_clients():
                    if not window.get("live") and client["class"] == window["class"] \
                            and (not exact or client["title"] == window["title"]):
                        self.claim(window, client)

    def open_terminals(self):
        for window in self.windows:
            if "tab" not in window:
                continue
            tab = window["tab"]
            command = ["xdg-terminal-exec", f"--dir={tab['dir'] if os.path.isdir(tab['dir']) else HOME}"]
            if window["class"] not in ("com.mitchellh.ghostty", "foot", "Alacritty", "kitty"):
                command.append(f"--app-id={window['class']}")
            command += ["-e", "env"]
            if tab["command"]:
                command.append(f"SESSION_RESTORE_COMMAND={tab['command']}")
                if tab["exit"]:
                    command.append("SESSION_RESTORE_EXIT=1")
            open_already = {client["address"] for client in hypr("clients")}
            start(*command, "bash", "--rcfile", str(HERE / "shell.bash"), "-i")
            deadline = time.time() + 10
            while not window.get("live") and time.time() < deadline:
                time.sleep(0.1)
                for client in self.new_clients():
                    if client["address"] not in open_already and name(client["pid"]) in TERMINALS:
                        self.claim(window, client)
                        break

    def open_apps(self):
        self.match_browsers()
        wanted = [window for window in self.windows if window.get("command")]
        # Several windows of one process: start it once and see what it reopens.
        for command in {w.get("pid"): w["command"] for w in wanted}.values():
            start(*command)
        deadline = time.time() + 30
        while time.time() < deadline and not all(window.get("live") for window in wanted):
            time.sleep(0.5)
            for client in self.new_clients():
                for window in wanted:
                    if not window.get("live") and window["class"] in (client["initialClass"], client["class"]):
                        self.claim(window, client)
                        break

    def arrange(self, windows):
        workspace, monitor = windows[0]["workspace"], windows[0]["monitor"]
        special = workspace.startswith("special:")
        for window in windows:
            target = by_address(window["live"])
            dispatch(f'window.float({{ action = "on", {target} }})',
                     f"window.move({{ workspace = {lua(workspace)}, follow = false, {target} }})")
        if any(m["name"] == monitor for m in hypr("monitors")) and not special:
            dispatch(f"workspace.move({{ workspace = {lua(workspace)}, monitor = {lua(monitor)} }})")
        if not special:
            dispatch(f"focus({{ workspace = {lua(workspace)} }})")

        groups = {}
        for window in windows:
            groups.setdefault(tuple(window["group"]) or window["address"], []).append(window)
        floating = [members for members in groups.values() if members[0]["floating"]]
        tiled = [members for members in groups.values() if not members[0]["floating"]]
        # Windows only join a group while tiled, so this comes before any other is.
        for members in floating:
            if members[0]["group"]:
                self.tile(members[0])
                self.group(members)
                dispatch(f'window.float({{ action = "on", {by_address(members[0]["live"])} }})')
        leaves = [members[0] for members in tiled]
        if leaves:
            if leaves[0]["layout"] == "scrolling":
                self.tile_columns(leaves)
            else:
                tree = split(leaves)
                self.tile(first_leaf(tree))
                self.tile_tree(tree)
        for members in tiled:
            self.group(members)
        for members in floating:
            self.float(next((w for w in members if not w["hidden"]), members[0]))
        for window in windows:
            if window["fullscreen"]:
                mode = "maximized" if window["fullscreen"] == 1 else "fullscreen"
                dispatch(f'window.fullscreen({{ mode = "{mode}", action = "set", {by_address(window["live"])} }})')

    @staticmethod
    def tile(window):
        target = by_address(window["live"])
        dispatch(f'window.float({{ action = "off", {target} }})', f"focus({{ {target} }})")

    def tile_tree(self, node):
        """Divide the space that the node's first window has, as it was divided."""
        if "live" in node:
            return
        before, after = node["parts"]
        dispatch(f"focus({{ {by_address(first_leaf(before)['live'])} }})",
                 f'layout("preselect {"d" if node["axis"] else "r"}")')
        for _ in range(3):
            self.tile(first_leaf(after))
            if dispatch(f'layout("splitratio {node["ratio"]:.4f} exact")'):
                break
            time.sleep(0.3)  # another window took the focus, or it isn't tiled yet
        self.tile_tree(before)
        self.tile_tree(after)

    def tile_columns(self, windows):
        inner, outer = gaps()
        column = None
        for window in sorted(windows, key=lambda w: w["at"]):
            self.tile(window)
            if column is not None and abs(window["at"][0] - column) < 5:
                dispatch('layout("consume_or_expel prev")')
                continue
            column = window["at"][0]
            share = (window["size"][0] + 2 * inner) / (window["screen"][2] - 2 * outer)
            dispatch(f'layout("colresize {min(share, 1):.4f}")')

    def group(self, members):
        if not members[0]["group"]:
            return
        dispatch(f"focus({{ {by_address(members[0]['live'])} }})", "group.toggle()")
        for window in members[1:]:
            dispatch(f"focus({{ {by_address(members[0]['live'])} }})", 'layout("preselect r")')
            self.tile(window)
            grouped = next(c["grouped"] for c in hypr("clients") if c["address"] == window["live"])
            if members[0]["live"] not in grouped:
                dispatch(f'window.move({{ into_group = "l", {by_address(window["live"])} }})')
        for window in members:
            if not window["hidden"]:
                dispatch(f"focus({{ {by_address(window['live'])} }})")

    @staticmethod
    def float(window):
        """Same place on the screen, even if the screen is another size now."""
        live = next((c for c in hypr("clients") if c["address"] == window["live"]), None)
        monitor = next((m for m in hypr("monitors") if live and m["id"] == live["monitor"]), None)
        if not monitor:
            return
        x, y, width, height = window["screen"]
        now = logical_size(monitor)
        size = [min(window["size"][i], now[i]) for i in (0, 1)]
        room = [(max(width - window["size"][0], 1), now[0] - size[0]), (max(height - window["size"][1], 1), now[1] - size[1])]
        share = [min(max((window["at"][i] - (x, y)[i]) / room[i][0], 0), 1) for i in (0, 1)]
        at = [round((monitor["x"], monitor["y"])[i] + share[i] * room[i][1]) for i in (0, 1)]
        target = by_address(window["live"])
        dispatch(f"window.resize({{ x = {round(size[0])}, y = {round(size[1])}, {target} }})",
                 f"window.move({{ x = {at[0]}, y = {at[1]}, {target} }})")
        if window["pinned"]:
            dispatch(f"window.pin({{ {target} }})")

    def show_workspaces(self):
        for monitor in hypr("monitors"):
            special = monitor["specialWorkspace"]["name"]
            if special:
                dispatch(f"focus({{ monitor = {lua(monitor['name'])} }})",
                         f"workspace.toggle_special({lua(special.removeprefix('special:'))})")
        connected = {monitor["name"] for monitor in hypr("monitors")}
        for monitor, workspace in self.visible.items():
            if monitor in connected and int(workspace) > 0:
                dispatch(f"focus({{ monitor = {lua(monitor)} }})", f"focus({{ workspace = {lua(workspace)} }})")
        for window in self.windows:
            if window["focused"] and window.get("live") and not window["workspace"].startswith("special:"):
                dispatch(f"focus({{ {by_address(window['live'])} }})")


def gaps():
    """Space around windows, borders included: between them, and at the screen's edge."""
    sizes = []
    for option in ("general:gaps_in", "general:gaps_out", "general:border_size"):
        numbers = re.findall(r"\d+", run("hyprctl", "getoption", option).partition("\n")[0])
        sizes.append(int(numbers[0]) if numbers else 0)
    return sizes[0] + sizes[2], sizes[1]


def first_leaf(node):
    while "parts" in node:
        node = node["parts"][0]
    return node


def split(windows):
    """Work out from the windows' places how the screen was divided."""
    if len(windows) == 1:
        return windows[0]
    for axis in (0, 1):
        ordered = sorted(windows, key=lambda w: w["at"][axis])
        for i in range(1, len(ordered)):
            before, after = ordered[:i], ordered[i:]
            end = max(w["at"][axis] + w["size"][axis] for w in before)
            begin = min(w["at"][axis] for w in after)
            if end > begin + 2:
                continue
            low = min(w["at"][axis] for w in ordered)
            high = max(w["at"][axis] + w["size"][axis] for w in ordered)
            ratio = 2 * ((end + begin) / 2 - low) / (high - low)
            return {"axis": axis, "ratio": min(max(ratio, 0.1), 1.9), "parts": [split(before), split(after)]}
    # Overlapping, so it can't be known: next to each other will do.
    return {"axis": 0, "ratio": 2 / len(windows), "parts": [windows[0], split(windows[1:])]}


def browser(window_class=None):
    """Start a browser, with the windows and tabs of the saved session if it had any."""
    window_class = window_class or run("omarchy-cmd-default-browser").removesuffix(".desktop")
    session = load(SESSION) or {"windows": []}
    off = run("systemctl", "--user", "is-enabled", "session-restore.service") == "disabled"
    if off or not any(window.get("browser") and window["class"] == window_class for window in session["windows"]):
        os.execvp("omarchy-launch-browser-prewarm", ["omarchy-launch-browser-prewarm"])
    program, folder = BROWSERS[window_class]
    try:
        owner = name(os.readlink(f"{CONFIG}/{folder}/SingletonLock").rpartition("-")[2])
        running = owner.startswith(("chrom", "brave"))
    except OSError:
        running = False
    if not running:
        for saved in (STATE / "browsers" / folder).glob("*/Sessions"):
            target = Path(CONFIG) / folder / saved.parent.name / "Sessions"
            fresh = target.with_name("Sessions.new")
            shutil.rmtree(fresh, ignore_errors=True)
            shutil.copytree(saved, fresh)
            shutil.rmtree(target, ignore_errors=True)
            fresh.rename(target)
    # Without the last option, a browser that crashed asks first.
    os.execvp(program, [program, "--keep-alive-for-test", "--restore-last-session", "--hide-crash-restore-bubble"])


def status():
    session = load(SESSION)
    if not session:
        print("Nothing saved yet.")
        return
    for window in session["windows"]:
        what = [f"{tab['dir']}  {tab['command']}".rstrip() for tab in window.get("tabs", [])]
        what = what or [window.get("title") or shlex.join(window.get("command") or [])]
        print(f"workspace {window['workspace']}  {window['class']}  {' | '.join(what)}")


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else ""
    if action == "watch":
        watch()
    elif action == "browser":
        browser(*sys.argv[2:3])
    elif action == "status":
        status()
    elif action == "restore":
        Restore(load(sys.argv[2] if len(sys.argv) > 2 else SESSION)).run()
    else:
        sys.exit(__doc__.strip())


main()
