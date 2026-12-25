"""The app's MCP server over HTTP, from outside: every tool, who is let in, and slow clients.

    python mcp-http-test.py FOLDER [--work FOLDER]

FOLDER has ams-term.exe, ams-term-mcp.exe and ams-term-ssh.exe. Needs `pip install asyncssh`, for a
throwaway SSH server on this computer. The app gets a profile of its own and a free port: nothing of
yours is read or changed. Its window opens and takes the focus, for about a minute.
"""
import argparse, concurrent.futures, http.client, json, os, pathlib, shutil, socket, subprocess, sys, time

HERE = pathlib.Path(__file__).resolve().parent
parser = argparse.ArgumentParser()
parser.add_argument("folder")
parser.add_argument("--work", default=str(pathlib.Path.home() / "blood-port" / "mcp-e2e"))
opts = parser.parse_args()
exe = pathlib.Path(opts.folder).resolve() / "ams-term.exe"
work = pathlib.Path(opts.work) / str(os.getpid())
appdata, local, home, run = (work / n for n in ("appdata", "local", "home", "server"))
config, own = appdata / "amstech/ams-term/config", appdata / "ams-term-blood"
for d in (config, own, local, home, run / "root"):
    d.mkdir(parents=True)
checks = failed = 0
token, port = "", 0


def check(what, ok, more=""):
    global checks, failed
    checks += 1
    failed += not ok
    print(("ok    " if ok else "FAIL  ") + what + ("" if ok else f"   {str(more)[:600]}"), flush=True)


def until(what, seconds=15):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        got = what()
        if got:
            return got
        time.sleep(0.05)
    return None


def ask(body, headers=None, method="POST", path="/mcp", timeout=30, chunked=False, bearer=None):
    c = http.client.HTTPConnection("127.0.0.1", port, timeout=timeout)
    h = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
    if bearer != "":
        h["Authorization"] = "Bearer " + (bearer or token)
    h.update(headers or {})
    data = body if isinstance(body, (bytes, type(None))) else json.dumps(body).encode()
    if chunked:
        c.request(method, path, iter([data[:7], data[7:]]), h, encode_chunked=True)
    else:
        c.request(method, path, data, h)
    r = c.getresponse()
    out = r.status, dict((k.lower(), v) for k, v in r.getheaders()), r.read()
    c.close()
    return out


count = 0


def tool(name, _timeout=60, **args):
    """The text of a tool's answer and whether it is an error."""
    global count
    count += 1
    status, _, body = ask({"jsonrpc": "2.0", "id": count, "method": "tools/call", "params": {"name": name, "arguments": args}}, timeout=_timeout)
    reply = json.loads(body)
    if "result" not in reply:
        return json.dumps(reply), True
    return "".join(c["text"] for c in reply["result"]["content"]), bool(reply["result"].get("isError"))


def good(name, **args):
    text, bad = tool(name, **args)
    if bad:
        raise AssertionError(f"{name}: {text}")
    return json.loads(text)


def start(mode, on=True):
    global port, token
    if mode:
        (own / "agent-mode").write_text(mode)
    env = dict(os.environ, APPDATA=str(appdata), LOCALAPPDATA=str(local), USERPROFILE=str(home))
    env.pop("SHELL", None)
    app = subprocess.Popen([str(exe)], cwd=home, env=env)
    if on:
        if not until(lambda: (own / "mcp.json").exists() and (own / "mcp.json").read_text(), 20):
            stop(app)
            raise SystemExit("the MCP server did not start")
        told = json.loads((own / "mcp.json").read_text())
        port, token = told["port"], told["token"]
    return app


def stop(app):
    subprocess.run(["taskkill", "/F", "/T", "/PID", str(app.pid)], capture_output=True)
    app.wait(10)
    (own / "mcp.json").unlink(missing_ok=True)


def who_gets_in():
    ping = {"jsonrpc": "2.0", "id": 1, "method": "ping"}
    check("a ping is answered", ask(ping)[0] == 200)
    s, h, b = ask(ping, bearer="")
    check("no token: 401 with WWW-Authenticate", s == 401 and h.get("www-authenticate") == 'Bearer realm="ams-term"', (s, h))
    s, h, b = ask(ping, bearer="0" * 32)
    check("a wrong token: 401 invalid_token", s == 401 and 'error="invalid_token"' in h.get("www-authenticate", ""), (s, h))
    check("the refusal does not show the token", token.encode() not in b)
    check("an Origin is refused", ask(ping, {"Origin": "https://evil.example"})[0] == 403)
    check("another Host is refused", ask(ping, {"Host": "evil.example"})[0] == 403)
    s, h, _ = ask(None, method="GET")
    check("GET: 405 with Allow", s == 405 and h.get("allow") == "POST", (s, h))
    check("another path: 404", ask(ping, path="/other")[0] == 404)
    check("another type: 415", ask(ping, {"Content-Type": "text/plain"})[0] == 415)
    check("bad JSON: 400", ask(b"{nope")[0] == 400)
    check("a chunked body", ask(ping, chunked=True)[0] == 200)
    check("a body that is too large: 413", ask(b" " * 100, {"Content-Length": "4194305"})[0] == 413)
    big = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "ping", "params": {"x": "a" * 4000000}}).encode()
    check("a large body that fits", ask(big)[0] == 200)
    try:
        other = socket.create_connection((socket.gethostbyname(socket.gethostname()), port), 1)
        other.close()
        reached = not socket.gethostbyname(socket.gethostname()).startswith("127.")
    except OSError:
        reached = False
    check("it only listens on 127.0.0.1", not reached)


def protocol():
    s, _, b = ask({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "t", "version": "1"}}})
    r = json.loads(b)["result"]
    check("initialize", r["protocolVersion"] == "2025-06-18" and r["serverInfo"]["name"] == "ams-term", r)
    check("a notification: 202 and nothing", ask({"jsonrpc": "2.0", "method": "notifications/initialized"})[::2] == (202, b""))
    names = [t["name"] for t in json.loads(ask({"jsonrpc": "2.0", "id": 1, "method": "tools/list"})[2])["result"]["tools"]]
    check("33 tools", len(names) == 33 and len(set(names)) == 33, names)
    meta = {"io.modelcontextprotocol/protocolVersion": "2026-07-28", "io.modelcontextprotocol/clientCapabilities": {}, "io.modelcontextprotocol/clientInfo": {"name": "t", "version": "1"}}
    modern = {"MCP-Protocol-Version": "2026-07-28", "Mcp-Method": "tools/call", "Mcp-Name": "list_sessions"}
    s, _, b = ask({"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": "list_sessions", "arguments": {}, "_meta": meta}}, modern)
    check("a call of revision 2026-07-28", s == 200 and "result" in json.loads(b), b)
    s, _, b = ask({"jsonrpc": "2.0", "id": 1, "method": "tools/call", "params": {"name": "list_sessions", "arguments": {}, "_meta": meta}}, dict(modern, **{"Mcp-Name": "other"}))
    check("its headers must match", s == 400, (s, b))
    check("an unknown tool", "-32602" in tool("format_disk")[0])


def terminals():
    before = good("list_sessions")
    t = good("open_local_session", shell="cmd", cwd=str(home), title="Agente", cols=100, rows=30)
    sid = t["id"]
    check("open_local_session", t["kind"]["type"] == "local" and t["title"] == "Agente" and t["status"]["state"] == "connected", t)
    check("... with the size asked", (t["cols"], t["rows"]) == (100, 30), t)
    check("list_sessions has it", any(s["id"] == sid for s in good("list_sessions")) and len(good("list_sessions")) == len(before) + 1)
    r = good("run_command", session_id=sid, command="echo hola-mcp")
    check("run_command", r["exit_code"] == 0 and "hola-mcp" in r["output"] and not r["timed_out"], r)
    r = good("run_command", session_id=sid, command="cmd /c exit 3")
    check("... with its exit code", r["exit_code"] == 3, r)
    r = good("run_command", session_id=sid, command="ping -n 4 127.0.0.1", timeout_ms=700)
    check("... that takes too long", r["timed_out"], r)
    check("send_keys", good("send_keys", session_id=sid, keys=["Ctrl+C", "Enter"])["ok"])
    time.sleep(0.5)
    seq = next(s for s in good("list_sessions") if s["id"] == sid)["output_seq"]
    with concurrent.futures.ThreadPoolExecutor(4) as pool:
        plain = pool.submit(tool, "wait_for_output", session_id=sid, pattern="uno-dos", timeout_ms=15000, since_seq=seq)
        match = pool.submit(tool, "wait_for_output", session_id=sid, pattern=r"n=\d{3}\b", is_regex=True, timeout_ms=15000, since_seq=seq)
        time.sleep(0.4)
        t0 = time.monotonic()
        good("list_sessions")
        check("others are served while two wait", time.monotonic() - t0 < 1 and not plain.done(), time.monotonic() - t0)
        check("send_input", good("send_input", session_id=sid, text="echo uno-^dos n=1^23\r")["ok"])
        w = json.loads(plain.result()[0])
        check("wait_for_output", w["matched"] and "uno-dos" in w["text"], w)
        w = json.loads(match.result()[0])
        check("... with a regular expression", w["matched"] and "n=123" in w["text"], w)
    w = good("wait_for_output", session_id=sid, pattern="never", timeout_ms=300)
    check("... that never comes", w["timed_out"] and not w["matched"], w)
    check("... with a broken expression", tool("wait_for_output", session_id=sid, pattern="(", is_regex=True)[0].startswith("Wait failed: invalid regex"))
    o = good("read_output_since", session_id=sid, since_seq=seq)
    check("read_output_since", "uno-dos" in o["text"] and "\x1b" not in o["text"] and o["next_seq"] > seq, o)
    s = good("read_screen", session_id=sid, tail_scrollback=5)
    check("read_screen", any("uno-dos" in l for l in s["lines"]) and "scrollback_tail" in s and s["lines"][-1] != "", s)
    r = good("resize_session", session_id=sid, cols=90, rows=20)
    s = good("read_screen", session_id=sid)
    check("resize_session", r == {"ok": True, "session_id": sid, "cols": 90, "rows": 20} and (s["cols"], s["rows"]) == (90, 20), (r, s["cols"], s["rows"]))
    check("... with a size that is not one", tool("resize_session", session_id=sid, cols=0, rows=9)[0] == "Argument 'cols' is out of range")
    check("a file tool on a local terminal", tool("sftp_list", session_id=sid, path="/")[0] == f"Session '{sid}' does not have SFTP available")
    check("a terminal that is not there", tool("read_screen", session_id="t999") == ("Session 't999' not found", True))
    check("an argument that is missing", tool("send_input", session_id=sid) == ("Missing or invalid string argument 'text'", True))
    b = json.loads(ask({"jsonrpc": "2.0", "id": 1, "method": "resources/read", "params": {"uri": f"ams-term://session/{sid}/screen"}})[2])
    check("the screen as a resource", "uno-dos" in b["result"]["contents"][0]["text"], b)

    # Cancelled by a notification, in the older revisions.
    with concurrent.futures.ThreadPoolExecutor(1) as pool:
        t0 = time.monotonic()
        job = pool.submit(ask, {"jsonrpc": "2.0", "id": "stop-me", "method": "tools/call", "params": {"name": "wait_for_output", "arguments": {"session_id": sid, "pattern": "never", "timeout_ms": 20000}}})
        time.sleep(0.3)
        ask({"jsonrpc": "2.0", "method": "notifications/cancelled", "params": {"requestId": "stop-me"}})
        r = json.loads(job.result()[2])
        check("a call is cancelled", r.get("error", {}).get("code") == -32800 and time.monotonic() - t0 < 5, r)
    jobs(sid)
    check("close_session", good("close_session", session_id=sid) == {"closed": True, "session_id": sid})
    check("... and it is gone", all(s["id"] != sid for s in good("list_sessions")))


def jobs(sid):
    """Commands apart from the terminal, on this computer."""
    many = len(good("list_sessions"))
    r = good("exec_command", session_id=sid, command='echo "a b" & sort', stdin="z\r\ny\r\n")
    check("exec_command, with quotes and input", r["status"] == "finished" and r["exit_code"] == 0 and r["output"].replace(" ", "").split() == ['"ab"', "y", "z"] and "job_id" not in r, r)
    check("... that leaves nothing behind", good("list_jobs") == [])
    check("... and its terminal is not for agents", len(good("list_sessions")) == many)
    r = good("exec_command", session_id=sid, command="echo out& echo err 1>&2& exit 5")
    check("... both outputs and the exit code", r["exit_code"] == 5 and "out" in r["output"] and "err" in r["output"], r)
    r = good("exec_command", session_id=sid, command="cd", cwd=str(work))
    check("... in the folder asked", r["output"].strip().lower() == str(work).lower(), r)
    check("... that has to exist", tool("exec_command", session_id=sid, command="cd", cwd="C:\\nope-nope") == ("The folder 'C:\\nope-nope' does not exist", True))
    t0 = time.monotonic()
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        many = [pool.submit(good, "exec_command", session_id=sid, command=f"ping -n 3 127.0.0.1 >nul & echo {i}") for i in range(3)]
        said = [j.result()["output"].strip() for j in many]
    check(f"... three at once ({time.monotonic() - t0:.1f} s)", said == ["0", "1", "2"] and time.monotonic() - t0 < 5, said)
    slow = good("exec_command", session_id=sid, command="echo first & ping -n 60 127.0.0.1 >nul & echo last", timeout_ms=800)
    check("... one that goes on", slow["status"] == "running" and "first" in slow["output"] and slow["job_id"].startswith("job-") and "read_job" in slow["note"], slow)
    listed = good("list_jobs", session_id=sid)
    check("list_jobs", [j["job_id"] for j in listed] == [slow["job_id"]] and listed[0]["kind"] == "command", listed)
    more = good("read_job", job_id=slow["job_id"], since_seq=slow["next_seq"], wait_ms=300)
    check("read_job", more["status"] == "running" and more["output"] == "", more)
    t0 = time.monotonic()
    ended = good("stop_job", job_id=slow["job_id"])
    check("stop_job", ended["status"] == "stopped" and time.monotonic() - t0 < 4, ended)
    back = good("exec_command", session_id=sid, command="echo behind", background=True)
    check("... in the background", "job_id" in back, back)
    whole = good("read_job", job_id=back["job_id"], wait_ms=10000, until_done=True)
    check("... read once it ends", whole["status"] == "finished" and "behind" in whole["output"], whole)
    check("follow_log is for servers", tool("follow_log", session_id=sid, path="x")[0].startswith("follow_log needs an SSH or WSL session"))
    check("a job that is not there", tool("read_job", job_id="job-nope")[0] == "Job 'job-nope' not found: it was read to its end or it is too old")
    ps = good("open_local_session", shell="powershell")
    r = good("exec_command", session_id=ps["id"], command="Write-Output \"a 'b' \u00f1\"; cmd /c exit 3")
    check("exec_command, PowerShell", r["exit_code"] == 3 and r["output"].strip() == "a 'b' \u00f1", r)
    r = good("exec_command", session_id=ps["id"], command="Get-Item C:\\Windows | Select-Object Name, Mode # a table")
    check("... a table", r["exit_code"] == 0 and "Windows" in r["output"], r)
    good("close_session", session_id=ps["id"])


def far_jobs(sid, root):
    """The same on a server, and folders made alike."""
    r = good("exec_command", session_id=sid, command="job-cat", stdin="por la tuber\u00eda")
    check("exec_command on a server, with input", r["exit_code"] == 0 and r["output"] == "got por la tuber\u00eda", r)
    r = good("exec_command", session_id=sid, command="job-fail")
    check("... both outputs and the exit code", r["exit_code"] == 7 and "out" in r["output"] and "err" in r["output"], r)
    r = good("exec_command", session_id=sid, command="job-forever", timeout_ms=3000)
    check("... one that goes on", r["status"] == "running" and "started" in r["output"], r)
    check("... stopped, also there", good("stop_job", job_id=r["job_id"])["status"] == "stopped" and until(lambda: (run / "job-ended.txt").exists(), 5))
    r = good("follow_log", session_id=sid, path="/var/log/it's.log", filter="a|b")
    check("follow_log", r["status"] == "running" and "line 0" in r["output"] and (run / "tail.txt").read_text().startswith("tail -n 50 -F -- '/var/log/it'"), r)
    more = good("read_job", job_id=r["job_id"], since_seq=r["next_seq"], wait_ms=5000)
    check("... with what comes next", "line " in more["output"] and "line 0\n" not in more["output"], more)
    good("stop_job", job_id=r["job_id"])
    src, back = home / "tree", home / "tree-back"
    (src / "sub").mkdir(parents=True)
    (src / "a.txt").write_text("hello")
    (src / "sub/b.txt").write_text("b")
    (src / "no.log").write_text("no")
    dry = good("sync_directory", session_id=sid, direction="upload", local_path=str(src), remote_path="/copy", exclude=["*.log"])
    check("sync_directory only tells at first", "would upload a.txt (5 bytes, new)" in dry["output"] and dry["exit_code"] == 0 and not (root / "copy").exists(), dry)
    did = good("sync_directory", session_id=sid, direction="upload", local_path=str(src), remote_path="/copy", exclude=["*.log"], dry_run=False)
    check("... and then does it", did["exit_code"] == 0 and (root / "copy/sub/b.txt").read_text() == "b" and not (root / "copy/no.log").exists(), did)
    did = good("sync_directory", session_id=sid, direction="download", local_path=str(back), remote_path="/copy", dry_run=False)
    check("... the other way", (back / "a.txt").read_text() == "hello" and "Done: download 2 file(s)" in did["output"], did)
    text, bad = tool("sync_directory", session_id=sid, direction="upload", local_path="x", remote_path="/copy")
    check("... with a reason when it can't", bad and text == "local_path must be an absolute path", text)


def slow_clients():
    lazy = [socket.create_connection(("127.0.0.1", port)) for _ in range(70)]
    for s in lazy:
        try:
            s.sendall(b"POST /mcp HTTP/1.1\r\nHost: 127.0.0.1\r\nX-Slow: ")
        except OSError:
            pass
    half = socket.create_connection(("127.0.0.1", port))
    half.sendall(f"POST /mcp HTTP/1.1\r\nHost: 127.0.0.1\r\nAuthorization: Bearer {token}\r\nContent-Type: application/json\r\nContent-Length: 1000\r\n\r\n{{".encode())
    worst = 0
    for _ in range(10):
        t0 = time.monotonic()
        good("list_sessions")
        worst = max(worst, time.monotonic() - t0)
    check(f"70 slow clients do not delay the others ({worst * 1000:.0f} ms at most)", worst < 1, worst)
    for s in lazy + [half]:
        s.close()


def remote(ssh_port):
    root = run / "root"
    saved = good("list_saved_sessions")
    check("list_saved_sessions", [s["id"] for s in saved] == ["mcp-e2e-key"] and saved[0]["auth_method"] == "key_file" and saved[0]["tags"] == [], saved)
    t = good("open_ssh_session", saved_id="mcp-e2e-key")
    check("open_ssh_session, saved", t["kind"] == {"type": "ssh", "host": "127.0.0.1", "port": ssh_port, "username": "demo", "saved_id": "mcp-e2e-key"} and t["has_sftp"], t)
    good("wait_for_output", session_id=t["id"], pattern="ready", since_seq=0)
    good("send_input", session_id=t["id"], text="echo por-ssh\r")
    check("... and it is typed into", until(lambda: (run / "typed.txt").exists() and "por-ssh" in (run / "typed.txt").read_text()))
    files(t["id"], root, "saved key")
    far_jobs(t["id"], root)
    by_key = good("open_ssh_session", host="127.0.0.1", port=ssh_port, username="demo", key_path=str(run / "id"), title="Clave")
    check("open_ssh_session, with a key file", by_key["kind"]["saved_id"] is None and by_key["title"] == "Clave", by_key)
    check("... reaches the files", isinstance(good("sftp_list", session_id=by_key["id"], path="/"), list))
    word = good("open_ssh_session", host="127.0.0.1", port=ssh_port, username="clave", password="prueba123")
    w = good("wait_for_output", session_id=word["id"], pattern="ready", since_seq=0, timeout_ms=8000)
    check("open_ssh_session, with a password", w["matched"], w)
    check("... which is not shown", "prueba123" not in json.dumps(good("read_output_since", session_id=word["id"])))
    check("... reaches the files", isinstance(good("sftp_list", session_id=word["id"], path="/"), list))
    r = good("exec_command", session_id=word["id"], command="job-cat", stdin="x")
    check("... and runs commands apart", r["output"] == "got x", r)
    text, bad = tool("open_ssh_session", host="127.0.0.1", port=1, username="demo")
    check("a server that is not there", bad and text.startswith("Failed to open SSH session: "), text)
    check("an unknown saved session", tool("open_ssh_session", saved_id="nope")[0].startswith("Failed to open SSH session: "))
    check("neither one nor the other", tool("open_ssh_session")[0] == "Failed to open SSH session: host or saved_id is required")
    for s in (t, by_key, word):
        good("close_session", session_id=s["id"])
    check("the file made for a session goes with it", until(lambda: not list((local / "ams-term-blood/ask").glob("mcp-*"))))


def files(sid, root, who):
    check("sftp_mkdir", good("sftp_mkdir", session_id=sid, path="/d") == {"ok": True, "path": "/d"} and (root / "d").is_dir())
    check("sftp_write", good("sftp_write", session_id=sid, path="/d/a.txt", content="ñandú\n") == {"ok": True, "bytes_written": 8, "path": "/d/a.txt"} and (root / "d/a.txt").read_bytes() == "ñandú\n".encode())
    check("sftp_read", tool("sftp_read", session_id=sid, path="/d/a.txt") == ("ñandú\n", False))
    check("... only its start", tool("sftp_read", session_id=sid, path="/d/a.txt", max_bytes=3)[0] == "ña")
    row = good("sftp_list", session_id=sid, path="/d")
    check("sftp_list", len(row) == 1 and row[0]["name"] == "a.txt" and row[0]["path"] == "/d/a.txt" and row[0]["size"] == 8 and not row[0]["is_dir"], row)
    big = "0123456789abcde\n" * 200000
    t0 = time.monotonic()
    with concurrent.futures.ThreadPoolExecutor(1) as pool:
        job = pool.submit(tool, "sftp_write", session_id=sid, path="/d/big", content=big)
        worst = 0
        while not job.done():
            t1 = time.monotonic()
            good("list_sessions")
            worst = max(worst, time.monotonic() - t1)
        text, bad = job.result()
    check(f"... 3 MB, with others served meanwhile ({worst * 1000:.0f} ms at most)", not bad and (root / "d/big").read_text() == big and worst < 1.5, (text, worst))
    src, back = home / "sube.bin", home / "baja.bin"
    src.write_bytes(os.urandom(3000000))
    check("sftp_upload", good("sftp_upload", session_id=sid, local_path=str(src), remote_path="/d/sube.bin")["bytes"] == 3000000 and (root / "d/sube.bin").read_bytes() == src.read_bytes())
    check("sftp_download", good("sftp_download", session_id=sid, remote_path="/d/sube.bin", local_path=str(back))["bytes"] == 3000000 and back.read_bytes() == src.read_bytes())
    check("a file that is not there", tool("sftp_read", session_id=sid, path="/nope")[0].startswith("SFTP read failed: "))
    check("sftp_delete, a folder with something", tool("sftp_delete", session_id=sid, path="/d", is_dir=True)[0].startswith("SFTP remove directory failed: "))
    for name in ("a.txt", "big", "sube.bin"):
        good("sftp_delete", session_id=sid, path="/d/" + name)
    check("sftp_delete", good("sftp_delete", session_id=sid, path="/d", is_dir=True) == {"ok": True, "path": "/d", "is_dir": True} and not (root / "d").exists())


def last_one():
    for s in good("list_sessions"):
        good("close_session", session_id=s["id"])
    left = good("list_sessions")
    # What agents did is still to be read, and that keeps the window without another terminal.
    check("closing the last terminal does not close the app", len(left) <= 1, left)


server = app = None
try:
    server = subprocess.Popen([sys.executable, "-I", str(HERE / "ssh-test/server.py"), str(run)], stderr=open(work / "server.txt", "w"))
    if not until(lambda: (run / "ready").exists(), 20):
        raise SystemExit("the test server did not start: " + (work / "server.txt").read_text())
    ssh_port = int((run / "port").read_text())
    key = (run / "known_hosts").read_text().split("\n")[0].split(" ", 1)[1].strip()
    (config / "known_hosts.toml").write_text(f'"127.0.0.1:{ssh_port}" = "{key}"\n')
    (config / "sessions.toml").write_text(f'[[sessions]]\nid = "mcp-e2e-key"\nname = "Real"\nhost = "127.0.0.1"\nport = {ssh_port}\nusername = "demo"\nauth_method = "key_file"\nkey_path = \'{run / "id"}\'\n')
    with socket.create_server(("127.0.0.1", 0)) as s:
        free = s.getsockname()[1]
    settings = f"# mine\nagent_port = {free}\nfont_size = 15.0\n"
    (config / "settings.toml").write_text(settings)
    (own / "welcomed").write_text("1\n1")

    # Without a word on it, agents may do everything, as in the Rust program.
    app = start("")
    now = (config / "settings.toml").read_text()
    check("the port of settings.toml", port == free, (port, free))
    check("a token of 32 digits is made and kept there", len(token) == 32 and f'agent_token = "{token}"' in now and "# mine\n" in now and "font_size = 15.0" in now, now.replace(token, "TOKEN"))
    for part in (who_gets_in, protocol, terminals, slow_clients, lambda: remote(ssh_port), last_one):
        try:
            part()
        except Exception as e:
            check(getattr(part, "__name__", "part"), False, repr(e))
        if app.poll() is not None:
            check("the app is still there", False, app.returncode)
            break
    stop(app)
    # What the graphics driver keeps for itself is not ours, and may be locked.
    leaks = [str(f.relative_to(work)) for f in work.rglob("*") if f.is_file() and "DXCache" not in f.parts and f.name != "settings.toml" and token.encode() in f.read_bytes()]
    check("the token is in no other file", not leaks, leaks)

    before = token
    app = start("read-only")
    check("the token is the same the next time", token == before)
    sid = good("list_sessions")[0]["id"]
    check("read only: reading works", "lines" in good("read_screen", session_id=sid) and good("list_saved_sessions"))
    refused = []
    for name, args in {"open_local_session": {}, "open_ssh_session": {}, "close_session": {"session_id": sid}, "send_input": {"session_id": sid, "text": "x"}, "send_keys": {"session_id": sid, "keys": ["Enter"]}, "run_command": {"session_id": sid, "command": "dir"}, "resize_session": {"session_id": sid, "cols": 9, "rows": 9}, "sftp_write": {"session_id": sid, "path": "/x", "content": ""}, "sftp_upload": {"session_id": sid, "local_path": "x", "remote_path": "x"}, "sftp_download": {"session_id": sid, "local_path": "x", "remote_path": "x"}, "sftp_mkdir": {"session_id": sid, "path": "/x"}, "sftp_delete": {"session_id": sid, "path": "/x"}}.items():
        refused.append(tool(name, **args) == ("AI permission mode is set to Read Only (write/exec blocked)", True))
    check("read only: the 12 tools that write are refused", len(refused) == 12 and all(refused), refused)
    stop(app)

    app = start("off")
    check("paused: every call is refused", [tool(n) for n in ("list_sessions", "open_local_session")] == [("AI agent access is Paused by the user", True)] * 2)
    stop(app)

    (own / "agent-mode").write_text("full")
    kept = (config / "settings.toml").read_text()
    (config / "settings.toml").write_text("agent_enabled = false\n" + kept)
    (own / "mcp.json").unlink(missing_ok=True)
    app = start("", on=False)
    time.sleep(3)
    try:
        socket.create_connection(("127.0.0.1", free), 1).close()
        listening = True
    except OSError:
        listening = False
    check("off: nothing listens", not listening and not (own / "mcp.json").exists() and app.poll() is None)
finally:
    if app and app.poll() is None:
        stop(app)
    if server:
        subprocess.run(["taskkill", "/F", "/T", "/PID", str(server.pid)], capture_output=True)
if not failed:
    shutil.rmtree(work, ignore_errors=True)
print(f"{checks - failed} of {checks} good" + (f"; the profile is in {work}" if failed else ""))
sys.exit(1 if failed else 0)
