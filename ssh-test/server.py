"""A small SSH server for the tests: loopback only, one throwaway key, SFTP inside one folder.

python server.py <folder>    (needs `pip install asyncssh`)
Writes in <folder>: id (the user's key), known_hosts, port, web (a page to reach through a tunnel) and typed.txt with what the shell got.
The shell only understands `echo` and `exit`: it never runs anything on this computer.
"""
import asyncio
import pathlib
import sys

import asyncssh

base = pathlib.Path(sys.argv[1])
root = base / "root"
root.mkdir(parents=True, exist_ok=True)


async def shell(process):
    if process.command:
        if "/proc/loadavg" in process.command:
            process.stdout.write("L 1.25\nMemTotal: 1000 kB\nMemAvailable: 400 kB\nU 5.0\nD 91%\n.\n")
            await process.stdin.read()
            process.exit(0)
            return
        # What the server would find: the command itself is tested with a real shell elsewhere.
        (base / "command.txt").write_text(process.command, encoding="utf8")
        # What the tests of the agents' jobs run: words of this server, not of this computer.
        if process.command.startswith("job-"):
            what = process.command.split()
            if what[0] == "job-cat":
                process.stdout.write("got " + (await process.stdin.read()))
            elif what[0] == "job-fail":
                process.stdout.write("out\n")
                process.stderr.write("err\n")
                process.exit(7)
                return
            elif what[0] == "job-forever":
                process.stdout.write("started\n")
                await asyncio.wait_for(process.wait_closed(), 60)
                (base / "job-ended.txt").write_text("yes")
            process.exit(0)
            return
        if process.command.startswith("tail -n "):
            (base / "tail.txt").write_text(process.command, encoding="utf8")
            for i in range(200):
                process.stdout.write(f"line {i}\n")
                await asyncio.sleep(0.3)
            process.exit(0)
            return
        if process.command.startswith("find "):
            process.stdout.write("/docs/dentro.txt:1:dentro\n/hola.txt:1:otro\n")
        process.exit(0)
        return
    process.stdout.write("test server ready\r\n$ ")
    while True:
        try:
            line = await process.stdin.readline()
        except (asyncssh.BreakReceived, asyncssh.TerminalSizeChanged):
            continue
        if not line:
            break
        line = line.strip()
        with open(base / "typed.txt", "a", encoding="utf8") as f:
            f.write(line + "\n")
        if line == "exit":
            break
        if line.startswith("echo "):
            process.stdout.write(line[5:] + "\r\n")
        process.stdout.write("$ ")
    process.exit(0)


class Server(asyncssh.SSHServer):
    # The user "clave" enters with a password, the others with the key.
    def password_auth_supported(self):
        return True

    def validate_password(self, username, password):
        return username == "clave" and password == "prueba123"

    def connection_requested(self, dest_host, dest_port, orig_host, orig_port):
        return dest_host in ("localhost", "127.0.0.1")


async def web(reader, writer):
    await reader.read(1000)
    writer.write(b"HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: 11\r\n\r\nvia tunnel!")
    await writer.drain()
    writer.close()


async def main():
    # Started again in the same folder, it is the same server: same keys, same port.
    if (base / "host").exists():
        host_key = asyncssh.read_private_key(str(base / "host"))
        old_port = int((base / "port").read_text())
    else:
        old_port = 0
        host_key = asyncssh.generate_private_key("ssh-ed25519")
        host_key.write_private_key(str(base / "host"))
        user_key = asyncssh.generate_private_key("ssh-ed25519")
        user_key.write_private_key(str(base / "id"))
        user_key.write_public_key(str(base / "id.pub"))
    server = await asyncssh.listen(
        "127.0.0.1", old_port, server_factory=Server, server_host_keys=[host_key],
        authorized_client_keys=str(base / "id.pub"), process_factory=shell,
        sftp_factory=lambda chan: asyncssh.SFTPServer(chan, chroot=str(root)))
    port = server.sockets[0].getsockname()[1]
    public = host_key.export_public_key().decode().strip()
    (base / "known_hosts").write_text(f"[127.0.0.1]:{port} {public}\n", newline="\n")
    site = await asyncio.start_server(web, "127.0.0.1", 0)
    (base / "web").write_text(str(site.sockets[0].getsockname()[1]))
    (base / "port").write_text(str(port))
    (base / "ready").write_text("1")
    await asyncio.Event().wait()


asyncio.run(main())
