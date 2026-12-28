"""Ejecutar solo en el runner con HOME temporal."""
import json
import os
import pathlib
import struct
import subprocess
import sys
import tempfile

key = "chrome-extension://aeflbljibolhaaklpplmbeekjcoegobl/"
with tempfile.TemporaryDirectory() as directory:
    proc = subprocess.Popen([sys.argv[1], key], stdin=subprocess.PIPE,
                            stdout=subprocess.PIPE, env=dict(os.environ, HOME=directory))
    msg = json.dumps("check").encode()
    result, _ = proc.communicate(struct.pack("<I", len(msg)) + msg, timeout=8)
    assert proc.returncode == 0
    assert len(result) == 4 + struct.unpack("<I", result[:4])[0]
    assert json.loads(result[4:]) == "closed"
    assert subprocess.run([sys.argv[1], "chrome-extension://unknown/"]).returncode != 0

