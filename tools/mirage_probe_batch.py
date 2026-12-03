"""Measure real CSS grenade throws in the loopback-only test session."""
import json
import os
import re
import socket
import struct
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOG = Path(os.environ['CSS_SM_LOG'])

def command(text):
    def packet(i, kind, payload):
        data = struct.pack('<ii', i, kind) + payload.encode() + b'\0\0'
        return struct.pack('<i', len(data)) + data
    with socket.create_connection(('127.0.0.1', 27028), timeout=3) as sock:
        sock.settimeout(2)
        def exact(size):
            result = b''
            while len(result) < size:
                chunk = sock.recv(size-len(result))
                if not chunk:
                    raise EOFError('RCON closed')
                result += chunk
            return result
        def receive():
            size = struct.unpack('<i', exact(4))[0]
            data = exact(size)
            return (*struct.unpack_from('<ii', data), data[8:-2].decode(errors='replace'))
        sock.sendall(packet(1, 3, os.environ['CSS_RCON_PASSWORD']))
        while True:
            ident, kind, _ = receive()
            if kind == 2:
                if ident != 1:
                    raise RuntimeError('RCON authentication failed')
                break
        sock.sendall(packet(2, 2, text))
        output = ''
        try:
            while True:
                _, _, result = receive()
                output += result
                sock.settimeout(.15)
        except (TimeoutError, EOFError):
            return output

if __name__ == '__main__':
    import sys
    cases = json.loads(Path(sys.argv[1]).read_text(encoding='utf-8-sig'))
    results = []
    target = ROOT/'build/probe-results.jsonl'
    target.parent.mkdir(parents=True,exist_ok=True)
    try:
        command('host_timescale 1; bot_stop 1')
        for case in cases:
            offset = LOG.stat().st_size
            response = command('mirage_probe ' + ' '.join(str(x) for x in case['parameters']))
            if 'PROBE begin' not in response:
                raise RuntimeError('Throw did not start: '+response)
            userid_match = re.search(r'userid=(\d+)', response)
            if not userid_match:
                raise RuntimeError('Probe did not identify thrower: '+response)
            userid = userid_match.group(1)
            deadline = time.monotonic()+12
            evidence = ''
            while time.monotonic()<deadline:
                time.sleep(.25)
                with LOG.open('rb') as stream:
                    stream.seek(offset)
                    lines=stream.read().decode(errors='replace').splitlines()
                matches=[line for line in lines if f'PROBE SMOKE userid={userid} ' in line]
                if matches:
                    evidence=matches[-1]
                    break
            record={**case,'detonation':evidence,'coverage_verified':False}
            with target.open('a',encoding='utf-8') as stream:
                stream.write(json.dumps(record,ensure_ascii=False)+'\n')
            print(json.dumps(record,ensure_ascii=False),flush=True)
            if not evidence:
                raise RuntimeError('No detonation evidence; stop instead of associating later events with next case')
    finally:
        command('host_timescale 1')
