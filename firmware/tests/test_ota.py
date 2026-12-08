# Desktop tests for the update protocol: python3 -m unittest discover firmware/tests
import base64
import hashlib
import os
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "loader"))
import ota  # noqa: E402


def send_file(u, path, data, chunk=96):
    replies = [u.handle("U BEGIN %s %d %s" % (path, len(data), hashlib.sha256(data).hexdigest()))]
    for i in range(0, len(data), chunk):
        replies.append(u.handle("U D " + base64.b64encode(data[i:i + chunk]).decode()))
    replies.append(u.handle("U END"))
    return replies


class UpdaterTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = self.tmp.name
        self.rebooted = []
        self.u = ota.Updater(root=self.root, reboot=lambda: self.rebooted.append(1))

    def tearDown(self):
        self.tmp.cleanup()

    def read(self, rel):
        with open(os.path.join(self.root, rel), "rb") as f:
            return f.read()

    def test_upload_and_commit(self):
        data = os.urandom(1000)
        replies = send_file(self.u, "app.py", data)
        self.assertEqual(replies[0], "U OK BEGIN app.py")
        self.assertEqual(replies[-2], "U OK 1000")
        self.assertEqual(replies[-1], "U OK END app.py")
        self.assertFalse(os.path.exists(os.path.join(self.root, "app", "app.py")))
        self.assertEqual(self.u.handle("U COMMIT"), "U OK COMMIT 1")
        self.assertEqual(self.read("app/app.py"), data)
        self.assertFalse(os.path.exists(os.path.join(self.root, "stage")))

    def test_subdirs_overwrite_and_ls(self):
        send_file(self.u, "app.py", b"old")
        self.u.handle("U COMMIT")
        send_file(self.u, "app.py", b"new!")
        send_file(self.u, "lib/leds.py", b"x" * 300)
        self.assertEqual(self.u.handle("U COMMIT"), "U OK COMMIT 2")
        self.assertEqual(self.read("app/app.py"), b"new!")
        self.assertEqual(self.u.handle("U LS"), "U OK LS app.py:4 lib/leds.py:300")

    def test_bad_hash_is_not_staged(self):
        data = b"hello world"
        self.u.handle("U BEGIN app.py %d %s" % (len(data), "0" * 64))
        self.u.handle("U D " + base64.b64encode(data).decode())
        self.assertEqual(self.u.handle("U END"), "U ERR END sha mismatch")
        self.assertEqual(self.u.handle("U COMMIT"), "U ERR COMMIT nothing staged")

    def test_short_and_long(self):
        data = b"abcdef"
        sha = hashlib.sha256(data).hexdigest()
        self.u.handle("U BEGIN app.py 6 " + sha)
        self.u.handle("U D " + base64.b64encode(b"abc").decode())
        self.assertEqual(self.u.handle("U END"), "U ERR END size 3 != 6")
        self.u.handle("U BEGIN app.py 2 " + sha)
        self.assertEqual(self.u.handle("U D " + base64.b64encode(data).decode()), "U ERR D too long")
        self.assertEqual(self.u.handle("U END"), "U ERR END no file")

    def test_paths_outside_app_are_refused(self):
        sha = "0" * 64
        for p in ["../main.py", "/main.py", "a/../../x", "a//b", "./x", "x/", "sp ace", ""]:
            r = self.u.handle("U BEGIN %s 1 %s" % (p, sha))
            self.assertTrue(r.startswith("U ERR BEGIN"), (p, r))
        self.assertFalse(os.path.exists(os.path.join(self.root, "main.py")))

    def test_abort_and_unknown(self):
        send_file(self.u, "app.py", b"zzz")
        self.assertEqual(self.u.handle("U ABORT"), "U OK ABORT")
        self.assertEqual(self.u.handle("U COMMIT"), "U ERR COMMIT nothing staged")
        self.assertEqual(self.u.handle("U NOPE"), "U ERR unknown NOPE")
        self.assertEqual(self.u.handle("U"), "U ERR unknown ")
        self.assertTrue(self.u.handle("U BEGIN app.py x " + "0" * 64).startswith("U ERR BEGIN"))

    def test_reboot(self):
        self.assertEqual(self.u.handle("U REBOOT"), "U OK REBOOT")
        self.assertEqual(self.rebooted, [1])


if __name__ == "__main__":
    unittest.main()
