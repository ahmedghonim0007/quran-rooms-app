#!/usr/bin/env python3
"""A headless second player for a سكون duel room.

Usage: python3 tool/duel_guest.py <ROOM-CODE> [--name سلمى] [--delay 6] [--wrong 0]

It joins through the same door the app uses — wss://ghonim-dml.pages.dev/api/duel/<code>/ws
with role=guest — answers the ten questions as they come, and prints every step
so the person running it can report exactly what happened. No dependencies
beyond the Python 3 standard library.
"""
import argparse
import base64
import json
import os
import socket
import ssl
import struct
import sys
import time
import urllib.parse

HOST = 'ghonim-dml.pages.dev'
HTTP = 'https://' + HOST


class WS:
    """The smallest websocket client that can sit in a duel room."""

    def __init__(self, code, name, photo=''):
        self.buf = b''
        path = '/api/duel/%s/ws?role=guest&name=%s&photo=%s' % (
            urllib.parse.quote(code), urllib.parse.quote(name), urllib.parse.quote(photo))
        raw = socket.create_connection((HOST, 443), timeout=20)
        self.s = ssl.create_default_context().wrap_socket(raw, server_hostname=HOST)
        key = base64.b64encode(os.urandom(16)).decode()
        req = ('GET %s HTTP/1.1\r\nHost: %s\r\nUpgrade: websocket\r\n'
               'Connection: Upgrade\r\nSec-WebSocket-Key: %s\r\n'
               'Sec-WebSocket-Version: 13\r\n\r\n' % (path, HOST, key))
        self.s.sendall(req.encode())
        while b'\r\n\r\n' not in self.buf:
            chunk = self.s.recv(4096)
            if not chunk:
                raise RuntimeError('the room closed the connection before it answered')
            self.buf += chunk
        head, self.buf = self.buf.split(b'\r\n\r\n', 1)
        first = head.split(b'\r\n')[0].decode(errors='replace')
        if '101' not in first:
            raise RuntimeError('the room refused the seat: %s' % first)

    def send(self, obj):
        data = json.dumps(obj, ensure_ascii=False).encode()
        mask = os.urandom(4)
        n = len(data)
        head = b'\x81'
        if n < 126:
            head += bytes([0x80 | n])
        elif n < 65536:
            head += bytes([0x80 | 126]) + struct.pack('>H', n)
        else:
            head += bytes([0x80 | 127]) + struct.pack('>Q', n)
        self.s.sendall(head + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(data)))

    def _need(self, n):
        while len(self.buf) < n:
            chunk = self.s.recv(65536)
            if not chunk:
                raise ConnectionError('the room closed')
            self.buf += chunk

    def recv(self, wait=0.2):
        """One text message, or None when nothing arrived in `wait` seconds."""
        self.s.settimeout(wait)
        try:
            self._need(2)
        except (socket.timeout, TimeoutError):
            return None
        b1, b2 = self.buf[0], self.buf[1]
        opcode = b1 & 0x0F
        n = b2 & 0x7F
        off = 2
        if n == 126:
            self._need(4)
            n = struct.unpack('>H', self.buf[2:4])[0]
            off = 4
        elif n == 127:
            self._need(10)
            n = struct.unpack('>Q', self.buf[2:10])[0]
            off = 10
        self._need(off + n)
        payload = self.buf[off:off + n]
        self.buf = self.buf[off + n:]
        if opcode == 0x8:
            raise ConnectionError('the room closed the socket')
        if opcode == 0x9:
            return None
        if opcode == 0xA:
            return None
        return payload.decode(errors='replace')


def say(line):
    print('%s %s' % (time.strftime('%H:%M:%S'), line), flush=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('code')
    ap.add_argument('--name', default='سلمى')
    ap.add_argument('--delay', type=float, default=6.0,
                    help='seconds to wait before answering each question; six '
                         'looks like a person, one and a half looks like a robot')
    ap.add_argument('--wrong', type=int, default=0,
                    help='answer this many questions wrong (they are the last ones)')
    ap.add_argument('--seconds', type=int, default=240, help='give up after this long')
    a = ap.parse_args()

    code = a.code.strip().upper()
    say('joining room %s as %s' % (code, a.name))
    ws = WS(code, a.name)
    say('seat taken')

    qs, start_at, host = [], 0, None
    plan = {}          # question index -> when to send the answer
    answered = set()
    deadline = time.time() + a.seconds
    ended = False

    while time.time() < deadline and not ended:
        raw = ws.recv(0.2)
        if raw:
            try:
                m = json.loads(raw)
            except ValueError:
                say('unreadable message: %r' % raw[:200])
                continue
            t = m.get('t')
            if t == 'hello':
                qs = m.get('qs') or []
                start_at = m.get('startAt') or 0
                h = m.get('host') or {}
                host = h.get('name')
                say('the room says: state=%s host=%s questions=%d' % (
                    m.get('state'), host or '-', len(qs)))
                exp = m.get('expiresAt') or 0
                if exp:
                    say('the room closes at %s (in %d seconds)' % (
                        time.strftime('%H:%M:%S', time.localtime(exp / 1000)),
                        max(0, int(exp / 1000 - time.time()))))
                if m.get('state') == 'playing':
                    say('already playing')
            elif t == 'start':
                say('the room says the round is starting')
            elif t == 'q':
                i = int(m.get('i', -1))
                if i < 0:
                    continue
                say('the room opened question %d' % (i + 1))
                plan[i] = time.time() * 1000 + int(a.delay * 1000)
            elif t == 'score':
                say('score: host %s / guest %s (%s answered %d %s)' % (
                    m.get('host'), m.get('guest'), m.get('who'), m.get('i'),
                    'right' if m.get('ok') else 'wrong'))
            elif t == 'end':
                h = m.get('host') or {}
                g = m.get('guest') or {}
                say('END  host %s: %s   guest %s: %s' % (
                    h.get('name'), h.get('score'), g.get('name'), g.get('score')))
                if (g.get('score') or 0) > (h.get('score') or 0):
                    say('the guest won')
                elif (g.get('score') or 0) < (h.get('score') or 0):
                    say('the host won')
                else:
                    say('a draw')
                ended = True
            elif t == 'done':
                say('that is my ten questions done')
            elif t == 'late':
                say('the room refused an answer for question %s: it is on %s now' % (
                    m.get('i'), m.get('cur')))
            elif t in ('closed', 'gone'):
                say('the room is closed (%s)' % t)
                ended = True
            else:
                say('room says: %s' % raw[:200])

        now = time.time() * 1000
        for i, due in sorted(plan.items()):
            if i in answered or now < due:
                continue
            answered.add(i)
            q = qs[i] if i < len(qs) else {}
            answers = q.get('answers') or []
            right = q.get('right', 0)
            wrong = i >= len(qs) - a.wrong and len(answers) > 1
            pick = (right + 1) % len(answers) if wrong else right
            ws.send({'t': 'ans', 'i': i, 'c': pick})
            say('question %d/%d answered: %s  (%s)' % (
                i + 1, len(qs), answers[pick] if pick < len(answers) else pick,
                'wrong on purpose' if wrong else 'the right one'))

    if not ended:
        say('stopped after %d seconds without an end message' % a.seconds)
    try:
        ws.s.close()
    except Exception:
        pass


def plan_from(start_at, qs, a, plan):
    """Question i is live from start_at + i*10s; answer a little into it."""
    for i in range(len(qs)):
        plan[i] = start_at + i * 10000 + int(a.delay * 1000)


if __name__ == '__main__':
    try:
        main()
    except Exception as e:
        say('FAILED: %s: %s' % (type(e).__name__, e))
        sys.exit(1)
