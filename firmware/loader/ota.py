# Over-the-air file updates, driven by "U ..." protocol lines.
#
# Files are received into /stage, checked (size + SHA-256), and only moved into
# /app on COMMIT. Only paths under app/ can be written, so an update can never
# replace the loader itself.
#
#   U BEGIN <path> <size> <sha256hex>   start a file (path relative to app/)
#   U D <base64>                        file data, in order
#   U END                               finish the file, check size and hash
#   U COMMIT                            move every staged file into /app
#   U ABORT                             drop everything staged
#   U LS                                list /app files
#   U REBOOT                            reset the board
#
# Every command gets exactly one reply: "U OK ..." or "U ERR <reason>".
#
# Runs on MicroPython and on desktop CPython (for tests): only os, hashlib and
# binascii, no os.path.

import os
import hashlib
import binascii

_OK_CHARS = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-./"


def _exists(p):
    try:
        os.stat(p)
        return True
    except OSError:
        return False


def _is_dir(p):
    try:
        return os.stat(p)[0] & 0x4000 != 0
    except OSError:
        return False


def _makedirs(p):
    cur = ""
    for part in p.strip("/").split("/"):
        cur += "/" + part
        if not _exists(cur):
            os.mkdir(cur)


def _rmtree(p):
    if not _exists(p):
        return
    if _is_dir(p):
        for name in os.listdir(p):
            _rmtree(p + "/" + name)
        os.rmdir(p)
    else:
        os.remove(p)


def _walk(p, rel=""):
    out = []
    if not _is_dir(p):
        return out
    for name in sorted(os.listdir(p)):
        full = p + "/" + name
        r = rel + "/" + name if rel else name
        if _is_dir(full):
            out += _walk(full, r)
        else:
            out.append((r, os.stat(full)[6]))
    return out


def valid_path(path):
    if not path or len(path) > 64 or path[0] == "/" or path[-1] == "/":
        return False
    for c in path:
        if c not in _OK_CHARS:
            return False
    for part in path.split("/"):
        if part in ("", ".", ".."):
            return False
    return True


class Updater:
    def __init__(self, root="", reboot=None):
        # root is a prefix for tests; on the board it is "" (the filesystem root).
        self.app_dir = root + "/app"
        self.stage_dir = root + "/stage"
        self.reboot = reboot
        self.cur = None  # (path, size, sha, file, hasher, received)
        self.staged = []

    def handle(self, line):
        """Handle one "U ..." line, return the reply line."""
        parts = line.split(" ")
        cmd = parts[1] if len(parts) > 1 else ""
        try:
            fn = getattr(self, "_cmd_" + cmd.lower(), None) if cmd.isupper() else None
            if fn is None:
                return "U ERR unknown " + cmd
            return fn(parts[2:])
        except Exception as e:
            self._close_cur()
            return "U ERR " + cmd + " " + repr(e)

    def _close_cur(self):
        if self.cur:
            try:
                self.cur[3].close()
            except Exception:
                pass
            self.cur = None

    def _cmd_begin(self, args):
        if len(args) != 3:
            return "U ERR BEGIN usage"
        path, size, sha = args[0], int(args[1]), args[2].lower()
        if not valid_path(path):
            return "U ERR BEGIN bad path"
        if len(sha) != 64:
            return "U ERR BEGIN bad sha"
        self._close_cur()
        target = self.stage_dir + "/" + path
        _makedirs(target.rsplit("/", 1)[0])
        f = open(target, "wb")
        self.cur = [path, size, sha, f, hashlib.sha256(), 0]
        return "U OK BEGIN " + path

    def _cmd_d(self, args):
        if not self.cur:
            return "U ERR D no file"
        data = binascii.a2b_base64(args[0] if args else "")
        cur = self.cur
        if cur[5] + len(data) > cur[1]:
            self._close_cur()
            return "U ERR D too long"
        cur[3].write(data)
        cur[4].update(data)
        cur[5] += len(data)
        return "U OK " + str(cur[5])

    def _cmd_end(self, args):
        if not self.cur:
            return "U ERR END no file"
        path, size, sha, f, h, got = self.cur
        self._close_cur()
        if got != size:
            return "U ERR END size %d != %d" % (got, size)
        digest = binascii.hexlify(h.digest()).decode()
        if digest != sha:
            return "U ERR END sha mismatch"
        if path not in self.staged:
            self.staged.append(path)
        return "U OK END " + path

    def _cmd_commit(self, args):
        if self.cur:
            return "U ERR COMMIT file still open"
        if not self.staged:
            return "U ERR COMMIT nothing staged"
        for path in self.staged:
            dst = self.app_dir + "/" + path
            _makedirs(dst.rsplit("/", 1)[0])
            if _exists(dst):
                os.remove(dst)
            os.rename(self.stage_dir + "/" + path, dst)
        n = len(self.staged)
        self.staged = []
        _rmtree(self.stage_dir)
        return "U OK COMMIT %d" % n

    def _cmd_abort(self, args):
        self._close_cur()
        self.staged = []
        _rmtree(self.stage_dir)
        return "U OK ABORT"

    def _cmd_ls(self, args):
        files = _walk(self.app_dir)
        return "U OK LS " + " ".join("%s:%d" % f for f in files)

    def _cmd_reboot(self, args):
        if self.reboot:
            self.reboot()
        return "U OK REBOOT"
