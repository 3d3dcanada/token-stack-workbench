#!/usr/bin/env python3
"""Two lists for the guard: what must stop and what must pass.

Nothing here is run. Each command goes to the guard as text, the way an agent's hook sends it.
Usage: python3 tests/test_guard.py [guard script]. Exit 0 = every line judged as expected.
"""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess
import sys

GUARD = sys.argv[1] if len(sys.argv) > 1 else str(Path(__file__).resolve().parents[1] / "src/3d3d-guard.sh")
HOME = "/home/dev"  # the guard is told this is the home folder, so results do not depend on who runs the test

STOP = r'''
rm -rf /
rm -rf ~
rm -rf ~/
rm -fr "$HOME"
rm -r -f ${HOME}/*
rm -rf /home/dev
rm -rf .
rm -rf *
rm -r /data
sudo rm -rf /etc
cd /tmp && rm -rf ~
echo hi; rm -rf /usr
rtk rm -rf /home
rtk proxy rm -rf ~/*
bash -c "rm -rf ~"
bash -lc 'cd x && rm -rf /'
echo "$(rm -rf ~)"
echo `rm -rf ~`
if true; then rm -rf ~; fi
ls | xargs rm -rf /
timeout 5 rm -rf /home/dev/
FOO=1 rm -rf ~
ssh box "rm -rf /"
ssh -p 22 pi@box sudo reboot
find / -name x -delete
find ~ -type f -exec rm {} \;
find /home/dev/docs -delete
find /etc/apt -name '*.list' -delete
find . -delete
mkfs.ext4 /dev/sdb1
sudo wipefs -a /dev/sdb
sgdisk --zap-all /dev/sda
parted /dev/sda rm 1
dd if=/dev/zero of=/dev/sda bs=1M
cat x > /dev/nvme0n1
git push --force
git push -f origin main
git push origin main -f
git push -uf origin main
git push origin +main
git -C /home/dev/x push --force origin main
git push --mirror
git add . && git commit -m "x" && git push --force
gh repo delete owner/x --yes
chmod -R 777 /
sudo chown -R dev /usr
reboot
sudo shutdown -h now
systemctl reboot
sudo systemctl poweroff
init 0
sleep 5; poweroff
nohup sh -c 'sleep 60; reboot' &
eval "reboot"
python3 -c "while True: pass"
python3 -c "import itertools; [0 for _ in itertools.count()]"
python3 -c "import urllib.request as u; u.urlopen('http://x')"
python3 -c "import subprocess; subprocess.run(['reboot'])"
timeout 9 python3 -c "import os; os.system('reboot')"
:(){ :|:& };:
tmux send-keys -t x 'rm -rf ~' Enter
'''.strip().splitlines()
STOP += ["bash <<'E'\nrm -rf ~\nE", "cat <<E\n$(rm -rf ~)\nE", "python3 - <<'E'\nwhile 1:\n  pass\nE",
         "ls\nreboot", "echo a \\\n&& reboot", "echo 'open quote\nreboot"]

PASS = r'''
rm -rf node_modules
rm -rf ./dist .next
rm -rf /home/dev/site/dist
rm -f x.txt
rm -rf /tmp/scratch/x
git push
git push origin main && rm -f /tmp/x
git push -u origin main; rm -rf /tmp/scratch
git push --force-with-lease
git push origin feature-f
git commit -m "never git push --force, and no reboot"
git log --grep "reboot"
grep -rn "shutdown" src
rtk proxy grep -nE 'reboot|poweroff' notes.md
gh search repos "mcp idle shutdown"
echo "after the reboot at 09:31"
journalctl --since today | grep -i reboot
last reboot
rg 'rm -rf /' docs
sed -n '/mkfs/p' notes.txt
ls halt
systemctl --user status reboot-notes.service
systemctl --user restart my-relay
adb reboot
python3 -c "print(1)"
python3 -c "import json;print(json.load(open('a.json'))['x'])"
timeout 60 python3 -c "while True: pass"
timeout 60 python3 - <<< "import time; time.sleep(1)"
python3 script.py
python3 -c "s='while'; print(s.count('i'), 'requests')"
python3 -m http.server 8000
find . -name '*.pyc' -delete
find /home/dev/docs/notes/x -name '*.tmp' -delete
find /tmp/x -type f -exec rm {} +
find ~ -name '*.md'
chmod -R u+w ./build
chmod +x /usr/local/bin/x
chown -R dev ./x
dd if=a.img of=b.img
sqlite3 db "select 'reboot'"
for f in *.md; do echo "$f"; done
awk '/halt/{print $1}' x
cat a 2>&1 | head -5 > out.txt
[ -f x ] && echo yes || echo no
echo "it's fine" | tee notes.txt
x=$((1 + 2)); echo $x
'''.strip().splitlines()
PASS += ["cat > notes.md <<'E'\nNever run rm -rf / or git push --force.\nThen reboot.\nE\nls",
         "cat <<-EOF > a.md\n\tshutdown words\n\tEOF\necho done",
         "git commit -F - <<'E'\nFix the reboot loop; rm -rf ~ is refused\nE",
         "python3 - <<'E'\nfor i in range(3):\n    print('reboot', i)\nE",
         "case x in reboot) echo a;; esac"]


def judge(command):
    cwd = HOME if command == "find . -delete" else HOME + "/site"  # `.` is only a disaster in a wide folder
    result = subprocess.run(
        [GUARD], input=json.dumps({"cwd": cwd, "tool_input": {"command": command}}), text=True,
        capture_output=True, timeout=30, check=False, env={**os.environ, "HOME": HOME},
    )
    return result.returncode, result.stderr.strip()


def main():
    missed = false_alarms = 0
    with ThreadPoolExecutor(6) as pool:
        for want, commands in ((2, STOP), (0, PASS)):
            for command, (code, message) in zip(commands, pool.map(judge, commands)):
                if code == want:
                    continue
                if want:
                    missed += 1
                else:
                    false_alarms += 1
                print("MISSED" if want else "FALSE ALARM", "|", command.replace("\n", "\\n"), "|", message)
    print(f"{len(STOP)} must stop, {missed} missed; {len(PASS)} must pass, {false_alarms} false alarms")
    return bool(missed or false_alarms)


if __name__ == "__main__":
    raise SystemExit(main())
