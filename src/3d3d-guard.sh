#!/usr/bin/env bash
# 3D3D catastrophe guard — PreToolUse hook for Bash.
# Philosophy: let the AI act freely, but hard-block the handful of commands
# that are never "oops, undo it": recursive deletes of home/root/cwd, disk
# wipes, fork bombs, force/mirror pushes, repo deletion, recursive perms on
# system roots, and power/reboot.
# Blocking is GUARANTEED here (runs even under bypassPermissions). Exit 2 = block.
# Fail-OPEN by design: if the input is not readable, allow (never break normal work).
#
# Since December 2026 it reads the command the way the shell does and judges only what would RUN: the
# command word of each part, `$(...)`, `bash -c "..."`, `ssh host "..."`, a heredoc fed to a shell.
# Words in a grep, a commit message, a note or a file name are not commands. If the reader fails on a
# command, the old rule (dangerous words anywhere) is used, so a strange command is judged harder.
# Test after any change: python3 tests/test_guard.py
#
# It deliberately does NOT block project-local deletes like `rm -rf node_modules`, or deletes of paths
# nested inside a project.

input=$(cat)

verdict=$(GUARD_INPUT_JSON="$input" python3 -I - <<'PY' 2>/dev/null
import ast, sys, json, re, os

try:
    d = json.loads(os.environ.get("GUARD_INPUT_JSON", "") or "{}")
    cmd = d.get("tool_input", {}).get("command", "") or ""
    cwd = d.get("cwd") or ""
except Exception:
    print("ALLOW"); sys.exit(0)

if not cmd.strip():
    print("ALLOW"); sys.exit(0)


class Block(Exception):
    pass


def block(reason):
    raise Block(reason)


home = os.path.expanduser("~")

# --- the shell reader -------------------------------------------------------------------------


class Cmd:
    def __init__(self):
        self.words, self.targets, self.bodies = [], [], []


def close_paren(s, i):
    """Index of the ) that closes the ( before i, skipping quotes."""
    depth = 1
    while i < len(s):
        c = s[i]
        if c == "\\":
            i += 1
        elif c == "'":
            i = s.index("'", i + 1)
        elif c == '"':
            i += 1
            while s[i] != '"':
                if s[i] == "\\":
                    i += 1
                elif s[i] == "$" and s[i + 1:i + 2] == "(":
                    i = close_paren(s, i + 2)
                i += 1
        elif c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if not depth:
                return i
        i += 1
    raise ValueError("open paren")


def substitutions(s):
    """Text of each $(...) and `...` in a string the shell expands."""
    out, i = [], 0
    while i < len(s):
        if s[i] == "\\":
            i += 1
        elif s[i] == "$" and s[i + 1:i + 2] == "(":
            j = close_paren(s, i + 2)
            out.append(s[i + 2:j]); i = j
        elif s[i] == "`":
            j = s.index("`", i + 1)
            out.append(s[i + 1:j]); i = j
        i += 1
    return out


def read(s):
    """-> (simple commands, nested command texts, text outside quotes and heredocs)"""
    cmds, nested, bare = [], [], []
    cur, word, has, redir = Cmd(), [], False, None
    waiting = []  # heredocs whose body starts after this line

    def end_word():
        nonlocal word, has, redir
        if has:
            w = "".join(word)
            if redir is None:
                cur.words.append(w)
            elif redir == "<<<":
                cur.bodies.append(w)
            elif redir[:2] != "<<":
                cur.targets.append(w)
            redir = None
        word, has = [], False

    def end_cmd():
        nonlocal cur
        end_word()
        if cur.words or cur.targets or cur.bodies:
            cmds.append(cur)
        cur = Cmd()

    i, n = 0, len(s)
    while i < n:
        c = s[i]
        if c == "\\":
            if s[i + 1:i + 2] != "\n":
                word.append(s[i + 1:i + 2]); has = True
            i += 2; continue
        if c == "'" or (c == "$" and s[i + 1:i + 2] == "'"):
            k = i + (2 if c == "$" else 1)
            j = k
            while s[j] != "'":
                j += 2 if c == "$" and s[j] == "\\" else 1
            word.append(s[k:j]); has = True; i = j + 1; continue
        if c == '"':
            j = i + 1
            while s[j] != '"':
                if s[j] == "\\":
                    j += 1
                elif s[j] == "$" and s[j + 1:j + 2] == "(":
                    j = close_paren(s, j + 2)
                j += 1
            inner = s[i + 1:j]
            nested += substitutions(inner)
            word.append(re.sub(r'\\(["\\$`\n])', r"\1", inner)); has = True; i = j + 1; continue
        if (c == "$" or c in "<>") and s[i + 1:i + 2] == "(":
            j = close_paren(s, i + 2)
            nested.append(s[i + 2:j]); word.append("$()"); has = True; i = j + 1; continue
        if c == "`":
            j = s.index("`", i + 1)
            nested.append(s[i + 1:j]); word.append("$()"); has = True; i = j + 1; continue
        if c == "#" and not has:
            while i < n and s[i] != "\n":
                i += 1
            continue
        bare.append(c)
        if c == "<" and s[i:i + 3] == "<<<":
            end_word(); redir = "<<<"; i += 3; continue
        if c == "<" and s[i:i + 2] == "<<":
            end_word()
            m = re.compile(r"<<(-?)[ \t]*(\\?)((?:'[^'\n]*'|\"[^\"\n]*\"|[^\s;&|<>()'\"])+)").match(s, i)
            raw = m.group(3)
            quoted = bool(m.group(2)) or "'" in raw or '"' in raw
            waiting.append((cur, raw.replace("'", "").replace('"', ""), bool(m.group(1)), quoted))
            i = m.end(); continue
        if c in "<>":
            if has and "".join(word).isdigit():
                word, has = [], False
            end_word()
            i += 1
            while i < n and s[i] in ">&|":
                i += 1
            redir = ">"; continue
        if c == "&" and s[i + 1:i + 2] == ">":
            end_word(); i += 1; continue
        if c == "\n":
            end_cmd()
            i += 1
            for owner, mark, strip, quoted in waiting:
                body = []
                while i < n:
                    j = s.find("\n", i)
                    j = n if j < 0 else j
                    line = s[i:j]; i = j + 1
                    if (line.lstrip("\t") if strip else line) == mark:
                        break
                    body.append(line)
                body = "\n".join(body)
                owner.bodies.append(body)
                if not quoted:
                    nested += substitutions(body)
            waiting = []
            continue
        if c in ";&|()":
            end_cmd(); i += 1; continue
        if c in " \t\r":
            end_word(); i += 1; continue
        word.append(c); has = True; i += 1
    end_cmd()
    return cmds, nested, "".join(bare)


# --- what each command would do ---------------------------------------------------------------

HOME_NAMES = ("~", "$home", "${home}", home.lower())
SYSTEM = ("/etc", "/usr", "/var", "/bin", "/sbin", "/lib", "/lib64", "/opt", "/boot", "/root", "/sys", "/proc", "/dev")
CATASTROPHIC = {"/", "/*", ".", "..", "*", "./*", "/home", "/home/*", "/data", "/data/*"}
for _h in HOME_NAMES:
    CATASTROPHIC |= {_h, _h + "/*", _h + "/.*"}
for _s in SYSTEM:
    CATASTROPHIC |= {_s, _s + "/*"}

DISK = r"^/dev/(sd|nvme|hd|disk|mmcblk|vd)"
SHELLS = {"bash", "sh", "zsh", "dash", "ksh", "fish"}
KEYWORDS = {"if", "then", "else", "elif", "do", "while", "until", "!", "{", "}", "time", "fi", "done", "esac"}
# Commands that run the command after them, with their options that take a value.
WRAPPERS = {
    "sudo": "-u -g -h -p -C -T -U -D -R -r -t --user --group --chdir", "doas": "-u -C", "env": "-u -C -S --unset --chdir",
    "nohup": "", "command": "", "builtin": "", "exec": "-a", "timeout": "-s -k --signal --kill-after",
    "nice": "-n --adjustment", "ionice": "-c -n -p", "setsid": "", "stdbuf": "-i -o -e", "rtk": "", "proxy": "",
    "xargs": "-n -I -P -L -s -d -E -a --max-args --max-procs --delimiter --arg-file",
    "systemd-run": "-p -u -M -H --property --unit --slice --working-directory --setenv -E", "watch": "-n --interval",
    "flock": "-w -E --timeout", "xvfb-run": "-s -n -f -e -w -p --server-args --server-num", "chrt": "", "taskset": "",
    "busybox": "", "time": "-f -o", "parallel": "-j", "unbuffer": "", "strace": "-e -o -p -s", "caffeinate": "",
}
LEADING_ARG = {"timeout": 1, "flock": 1, "chrt": 1, "taskset": 1}
WAITS = {"subprocess", "socket", "urllib", "requests", "httpx", "aiohttp", "asyncio", "threading", "multiprocessing",
         "http", "socketserver", "selectors", "sched", "websockets", "serial"}


def can_hang(code):
    """Inline python that can run for ever: a while loop, an endless iterator, a wait, a call outside."""
    try:
        tree = ast.parse(code)
    except (SyntaxError, ValueError):
        return bool(re.search(r"\bwhile\b|\bsleep\(|subprocess|urlopen", code))
    for n in ast.walk(tree):
        if isinstance(n, ast.While):
            return True
        if isinstance(n, ast.Import) and any(x.name.split(".")[0] in WAITS for x in n.names):
            return True
        if isinstance(n, ast.ImportFrom) and (n.module or "").split(".")[0] in WAITS:
            return True
        if isinstance(n, ast.Call):
            f = n.func
            name = f.id if isinstance(f, ast.Name) else f.attr if isinstance(f, ast.Attribute) else ""
            owner = f.value.id if isinstance(f, ast.Attribute) and isinstance(f.value, ast.Name) else ""
            if name in ("sleep", "input", "system", "popen", "cycle", "repeat") or (name == "iter" and len(n.args) > 1) \
                    or (name == "count" and owner in ("", "itertools")):
                return True
    return False


def norm(t):
    t = t.strip().lower()
    while len(t) > 1 and t.endswith("/"):
        t = t[:-1]
    return re.sub(r"/{2,}", "/", t)


def wide_root(p):
    """A place too wide for a delete that walks: a system tree, home, or a folder directly in home."""
    p = norm(p)
    if p in (".", "*", "./*"):
        return norm(cwd or "?") in CATASTROPHIC
    if p in CATASTROPHIC or any(p.startswith(x + "/") for x in SYSTEM):
        return not p.startswith("/var/tmp/")
    return any(p.startswith(h + "/") and "/" not in p[len(h) + 1:] for h in HOME_NAMES)


def words_anywhere(text):
    """The older, blunter rule: dangerous words anywhere in the text."""
    low = text.lower()
    if re.search(r"\b(shutdown|reboot|poweroff|halt)\b", low) or re.search(r"\binit\s+[06]\b", low):
        block("power off / reboot (you reboot manually)")
    if re.search(r"\b(mkfs|wipefs|blkdiscard)\b", low) or re.search(r"\bof=/dev/(sd|nvme|hd|disk|mmcblk|vd)", low):
        block("disk wipe")
    if re.search(r"\bgit\s+push\b[^\n;&|]*(--force(?!-with-lease)\b|\s-f\b|--mirror\b)", low):
        block("force/mirror push")
    if re.search(r"\bgh\s+repo\s+delete\b", low):
        block("gh repo delete — repository deletion")
    for m in re.finditer(r"\brm\s+((?:-\S+\s+)+)([^\n;&|]*)", low):
        if "r" in m.group(1) and any(norm(t.strip("\"',)]")) in CATASTROPHIC for t in m.group(2).split()):
            block("recursive delete of a catastrophic path")


def unwrap(w):
    """Drop VAR=x, keywords and wrappers. -> (words, ran under timeout)"""
    timed = False
    while w:
        if w[0] in KEYWORDS or re.match(r"^[A-Za-z_][A-Za-z0-9_]*\+?=", w[0]):
            w = w[1:]; continue
        name = os.path.basename(w[0])
        if name not in WRAPPERS:
            break
        timed = timed or name == "timeout"
        takes, skip, w = WRAPPERS[name].split(), LEADING_ARG.get(name, 0), w[1:]
        while w:
            if w[0].startswith("-") and len(w[0]) > 1:
                w = w[2:] if w[0] in takes else w[1:]
            elif skip:
                skip -= 1; w = w[1:]
            else:
                break
    return w, timed


def flags(args):
    return [a for a in args if a.startswith("-") and len(a) > 1]


def has_letter(args, letter):
    return any(not f.startswith("--") and letter in f[1:].lower() for f in flags(args))


def judge(c, timed, depth):
    for t in c.targets:
        if re.match(DISK, t.lower()):
            block("redirect to a raw disk device")
    w, t = unwrap(c.words)
    timed = timed or t
    if not w:
        return
    name, args = os.path.basename(w[0]).lower(), w[1:]
    low = [a.lower() for a in args]
    plain = [a for a in args if not a.startswith("-")]

    # --- commands that run the text they are given ---
    if name in SHELLS:
        for i, a in enumerate(args):
            if re.match(r"^-[a-z]*c$", a) and i + 1 < len(args):
                check(args[i + 1], timed, depth + 1)
                return
        if not plain or "-s" in args:
            for b in c.bodies:
                check(b, timed, depth + 1)
        return
    if name == "eval":
        check(" ".join(args), timed, depth + 1)
    if name == "su" and "-c" in args[:-1]:
        check(args[args.index("-c") + 1], timed, depth + 1)
    if name == "ssh":
        i = 0
        while i < len(args) and args[i].startswith("-"):
            i += 2 if re.match(r"^-[bcDEeFIiJLlmOopQRSWw]$", args[i]) else 1
        check(" ".join(args[i + 1:]), True, depth + 1)
        if not args[i + 1:]:
            for b in c.bodies:
                check(b, True, depth + 1)
    if name == "tmux" and any(x in args for x in ("send-keys", "send")):
        for a in plain:
            check(a, True, depth + 1)

    # --- inline code in another language ---
    code = None
    if re.match(r"^(python|pypy)[0-9.]*$", name):
        if "-c" in args[:-1]:
            code = args[args.index("-c") + 1]
        elif "-" in args or not plain:
            code = "\n".join(c.bodies)
        # A heredoc/-c python with an endless loop outlives the Bash tool's timeout
        # (the shell dies, python is orphaned) and once spun one core for 26 h.
        if code and not timed and can_hang(code):
            block("inline python that loops, waits or calls out, without a time limit; "
                  "prefix it with `timeout 600` (or longer) so a stuck one dies")
    elif name in ("node", "perl", "ruby") and any(f in args[:-1] for f in ("-e", "-E", "--eval")):
        code = args[[f in ("-e", "-E", "--eval") for f in args].index(True) + 1]
    if code and re.search(r"system|subprocess|popen|exec|spawn|`", code, re.I):
        words_anywhere(re.sub(r"[\"'\[\],()]+", " ", code))

    # --- recursive deletes ---
    if name == "rm" and (has_letter(args, "r") or "--recursive" in low):
        for op in plain:
            if norm(op) in CATASTROPHIC:
                block("recursive delete of a catastrophic path (%s)" % op)
    if name == "find":
        start = []
        for a in args:
            if a.startswith("-") or a in ("(", "!"):
                if a in ("-H", "-L", "-P"):
                    continue
                break
            start.append(a)
        runs = [i for i, a in enumerate(args) if a in ("-exec", "-execdir", "-ok", "-okdir")]
        wipes = "-delete" in args or any(os.path.basename(x) in ("rm", "shred") for i in runs for x in args[i + 1:i + 2])
        if wipes and any(wide_root(p) for p in start or ["."]):
            block("find with -delete/-exec rm over a system/home root")
        for i in runs:
            sub = Cmd(); sub.words = args[i + 1:]
            judge(sub, timed, depth + 1)

    # --- disk / partition wipes ---
    if name == "mkfs" or name.startswith("mkfs."): block("filesystem creation (mkfs) — disk wipe")
    if name in ("wipefs", "blkdiscard"): block("%s — disk wipe" % name)
    if name == "sgdisk" and any(a.startswith("--zap") or a in ("-Z", "-o") for a in args):
        block("sgdisk zap — partition table wipe")
    if name == "parted" and ("rm" in low or "mklabel" in low): block("parted — partition delete")
    if name == "dd" and any(re.match(DISK, a[3:]) for a in low if a.startswith("of=")):
        block("dd raw write to a disk device")
    if name in ("shred", "tee", "cp") and plain and re.match(DISK, plain[-1].lower()):
        block("%s to a raw disk device" % name)

    # --- dangerous git / gh ---
    if name == "git":
        i = 0
        while i < len(args) and args[i].startswith("-"):
            i += 2 if args[i] in ("-C", "-c", "--git-dir", "--work-tree", "--namespace") else 1
        if args[i:i + 1] == ["push"]:
            rest = args[i + 1:]
            if "--force" in rest or "--mirror" in rest or has_letter(rest, "f") \
                    or any(a.startswith("+") and len(a) > 1 for a in rest):
                block("force/mirror push (use --force-with-lease yourself if you mean it)")
    if name == "gh" and [a for a in low if not a.startswith("-")][:2] == ["repo", "delete"]:
        block("gh repo delete — repository deletion")

    # --- recursive perms / ownership on a system root ---
    if name in ("chmod", "chown", "chgrp") and (has_letter(args, "r") or "--recursive" in low) \
            and any(norm(a) in CATASTROPHIC - {".", "*", "./*"} for a in plain):
        block("recursive %s on a system/home root" % name)

    # --- power / reboot ---
    if name in ("shutdown", "reboot", "poweroff", "halt") \
            or (name in ("init", "telinit") and low[:1] and low[0] in ("0", "6")) \
            or (name == "systemctl" and any(a in ("poweroff", "reboot", "halt", "kexec", "soft-reboot") for a in low)):
        block("power off / reboot (you reboot manually)")


def check(text, timed=False, depth=0):
    if depth > 6 or not text.strip():
        return
    try:
        cmds, nested, bare = read(text)
    except (ValueError, IndexError, AttributeError):
        words_anywhere(text)
        return
    if re.search(r":\s*\(\s*\)\s*\{\s*:\s*\|\s*:", bare):
        block("fork bomb")
    # `( ` ends a command, so a fork bomb's parts never look like one: matched on the bare text above.
    for c in cmds:
        judge(c, timed, depth)
    for s in nested:
        check(s, timed, depth + 1)


try:
    check(cmd)
    print("ALLOW")
except Block as b:
    print("BLOCK:" + str(b))
except Exception:
    try:
        words_anywhere(cmd)
        print("ALLOW")
    except Block as b:
        print("BLOCK:" + str(b))
PY
)

case "$verdict" in
  BLOCK:*)
    echo "🛑 3D3D guard BLOCKED: ${verdict#BLOCK:}. Run it yourself if you really mean it." >&2
    exit 2 ;;
  *)
    exit 0 ;;
esac
