"""Tests `ams-term-ssh admin-shell` with its own rights, so that Windows asks nothing: this script is the
other end of the channel. Usage: python admin-test.py PATH-OF-ams-term-ssh.exe"""
import ctypes, os, secrets, struct, subprocess, sys, time
from ctypes import wintypes as w

k = ctypes.WinDLL("kernel32", use_last_error=True)
k.CreateNamedPipeW.restype = w.HANDLE
k.CreateNamedPipeW.argtypes = [w.LPCWSTR] + [w.DWORD] * 6 + [w.LPVOID]
k.ConnectNamedPipe.argtypes = [w.HANDLE, w.LPVOID]
k.PeekNamedPipe.argtypes = [w.HANDLE, w.LPVOID, w.DWORD, w.LPVOID, w.LPVOID, w.LPVOID]
k.ReadFile.argtypes = [w.HANDLE, w.LPVOID, w.DWORD, w.LPVOID, w.LPVOID]
k.WriteFile.argtypes = [w.HANDLE, w.LPCVOID, w.DWORD, w.LPVOID, w.LPVOID]
k.CloseHandle.argtypes = [w.HANDLE]
START, READY, FAILED, DATA, RESIZE, EXITED, CLOSE = range(7)
CMD = os.path.join(os.environ["SystemRoot"], "System32", "cmd.exe")
failed = 0


def check(what, good):
    global failed
    failed += not good
    print("ok   " if good else "FAIL ", what)


class Shell:
    def __init__(self, folder, program, *args):
        name = "\\\\.\\pipe\\elevate-" + secrets.token_hex(16)
        self.pipe = k.CreateNamedPipeW(name, 0x80003, 8, 1, 1 << 18, 1 << 18, 0, None)
        self.child = subprocess.Popen([sys.argv[1], "admin-shell", name], creationflags=0x08000000)
        k.ConnectNamedPipe(self.pipe, None)
        self.buf, self.text = b"", b""
        self.send(START, struct.pack("<HH", 90, 25) + "\0".join((folder, program) + args).encode())

    def send(self, kind, data=b""):
        n = w.DWORD()
        k.WriteFile(self.pipe, struct.pack("<BI", kind, len(data)) + data, len(data) + 5, ctypes.byref(n), None)

    def next(self, limit=10):
        end = time.time() + limit
        while time.time() < end:
            if len(self.buf) >= 5:
                kind, size = struct.unpack("<BI", self.buf[:5])
                if len(self.buf) >= 5 + size:
                    data, self.buf = self.buf[5:5 + size], self.buf[5 + size:]
                    return kind, data
            there = w.DWORD()
            if not k.PeekNamedPipe(self.pipe, None, 0, None, ctypes.byref(there), None):
                return None, b""
            if there.value:
                part, n = ctypes.create_string_buffer(there.value), w.DWORD()
                k.ReadFile(self.pipe, part, there.value, ctypes.byref(n), None)
                self.buf += part.raw[:n.value]
            else:
                time.sleep(0.005)
        return None, b""

    def until(self, text):
        while text not in self.text:
            kind, data = self.next()
            if kind not in (READY, DATA):
                return False
            self.text += data
        return True


s = Shell("C:\\Windows", CMD)
check("it says that it is ready", s.next()[0] == READY)
check("the shell starts in its folder", s.until(b"C:\\Windows>"))
s.send(DATA, b"echo a%OS%b\r")
check("what is typed arrives, and its output comes back", s.until(b"aWindows_NTb"))
s.send(RESIZE, struct.pack("<HH", 70, 20))
s.send(DATA, b"mode con\r")
check("it has the new size", s.until(b"70"))
began = time.time()
s.send(DATA, b"for /L %i in (1,1,20000) do @echo line %i of many\r")
whole = s.until(b"line 20000 of many")
check(f"much output comes whole ({time.time() - began:.1f} s)", whole)
s.send(DATA, b"exit 7\r")
kind = DATA
while kind == DATA:
    kind, data = s.next()
check("and its exit code", kind == EXITED and struct.unpack("<i", data)[0] == 7)
k.CloseHandle(s.pipe)
check("then it ends", s.child.wait(10) == 0)

s = Shell("C:\\Windows", CMD, "/K", "set /a 1234*4")
check("arguments arrive", s.until(b"4936"))
k.CloseHandle(s.pipe)
check("without its terminal nothing goes on", s.child.wait(10) == 0)

s = Shell("C:\\Windows", "C:\\nothing\\here.exe")
kind, data = s.next()
check("a shell that isn't there is said", kind == FAILED and b"can't be started" in data)
s.child.wait(10)
check("other channels are refused", subprocess.run([sys.argv[1], "admin-shell", "\\\\.\\pipe\\other"]).returncode == 1)
sys.exit(1 if failed else 0)
