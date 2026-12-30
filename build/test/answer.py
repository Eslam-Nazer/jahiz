#!/usr/bin/env python3
"""Run a command on a terminal and answer its questions, for testing jahiz.sh.

  answer.py "Which PHP=2" "Install fonts=1" -- bash jahiz.sh

Each argument is <text in the question>=<answer>. Every other question gets Enter (the default).
Fails when an answer was never asked for, or when a question is asked twice.
"""
import os, pty, sys, re

i = sys.argv.index('--')
answers = dict(a.rsplit('=', 1) for a in sys.argv[1:i])
pid, fd = pty.fork()
if pid == 0:
    os.execvp(sys.argv[i + 1], sys.argv[i + 1:])
text, used, asked, bad = '', set(), set(), False
while True:
    try:
        data = os.read(fd, 65536)
    except OSError:
        break
    if not data:
        break
    out = data.decode('utf-8', 'replace')
    sys.stdout.write(re.sub(r'\r +still working[^\r\n]*', '', out)); sys.stdout.flush()
    text += out
    if re.search(r'(Enter = [^\n]*:|\[Y/n\]) $', text):
        question = [l for l in re.sub(r'\x1b\[[0-9;]*[mK]|\r', '', text).split('\n') if l.endswith('?') or '? (' in l or '? [Y/n]' in l][-1]
        if question in asked:
            print('\n!! asked twice: ' + question); bad = True
        asked.add(question)
        hit = [k for k in answers if k in question]
        used.update(hit)
        os.write(fd, ((answers[hit[0]] if hit else '') + '\n').encode())
        text = ''
status = os.waitpid(pid, 0)[1]
for k in set(answers) - used:
    print('!! never asked: ' + k); bad = True
sys.exit(1 if bad else os.WEXITSTATUS(status) if os.WIFEXITED(status) else 1)
