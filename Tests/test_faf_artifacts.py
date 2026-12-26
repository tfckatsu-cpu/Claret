"""Private outputs, capture acknowledgements and phase-specific evidence. No native game."""
import csv
import hashlib
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

KB = Path(__file__).resolve().parents[1] / "KnowledgeBase"
sys.path.insert(0, str(KB))
import faf_run as run
import faf_scenario as qa
import faf_frame as frame


class Worker:
    """Use the actual worker and pipe with synthetic pixels, never a Windows client."""
    exitcode = 0

    def __init__(self, target, args):
        self.target, self.args = target, args

    def start(self):
        self.target(*self.args)

    def join(self, seconds):
        pass

    def is_alive(self):
        return False

    def close(self):
        pass


class ArtifactTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.job = Path(tmp.name)

    def test_existing_or_late_destination_is_never_overwritten(self):
        dst = self.job / "result.json"
        def appeared(fd):
            self.assertFalse(dst.exists(), "canonical name visible during flush")
            dst.write_bytes(b"other owner's result")
        with patch.object(os, "fsync", appeared), self.assertRaises(FileExistsError):
            run.write_new(dst, b"new")
        with self.assertRaises(FileExistsError):
            run.write_new(dst, b"second attempt")
        self.assertEqual(list(self.job.iterdir()), [dst])
        self.assertEqual(dst.read_bytes(), b"other owner's result")

    def test_flush_failure_leaves_old_evidence_and_no_partial_final(self):
        old = self.job / "handwritten.csv"
        old.write_bytes(b"do not replace")
        for name in ("private-original-prefs.backup", "test-profile.prefs", "result.json", "game.log"):
            dst = self.job / name
            with self.subTest(name=name), patch.object(os, "fsync", side_effect=OSError(28, "disk full")), self.assertRaises(OSError):
                run.write_new(dst, b"sensitive bytes")
            self.assertEqual(list(self.job.iterdir()), [old])
        self.assertEqual(old.read_bytes(), b"do not replace")

    def test_short_write_and_late_close_failure_cannot_publish(self):
        fdopen = os.fdopen
        for failure in ("short", "close"):
            class Fault:
                def __init__(self, fd, mode):
                    self.file = fdopen(fd, mode)
                def __enter__(self): return self
                def __exit__(self, *exc):
                    self.file.close()
                    if failure == "close": raise OSError(28, "close failed")
                def write(self, data):
                    return self.file.write(data[:2] if failure == "short" else data)
                def flush(self): self.file.flush()
                def fileno(self): return self.file.fileno()
            with self.subTest(failure=failure), patch.object(os, "fdopen", Fault), self.assertRaises(OSError):
                run.write_new(self.job / "result.json", b"0123456789")
            self.assertFalse(any(self.job.iterdir()), "did not finish; no evidence or partial output")

    @unittest.skipIf(os.name == "nt", "POSIX file-size limit; fault-injection cases also cover Windows")
    def test_actual_limited_writer_does_not_publish_partial_artifacts(self):
        script = """
import os, resource, signal, sys
from pathlib import Path
sys.path.insert(0, sys.argv[1])
import faf_run as runner, faf_frame as frame
signal.signal(signal.SIGXFSZ, signal.SIG_IGN)
resource.setrlimit(resource.RLIMIT_FSIZE, (192,192))
root = Path(sys.argv[2])
for name in ("private-original-prefs.backup", "result.json", "01-panel.png"):
    dst = root/name
    try:
        if dst.suffix == ".png": frame.save_png(dst,os.urandom(64*64*4),64,64)
        else: runner.write_new(dst,b"X"*8192)
    except (OSError,ValueError): pass
    else: raise AssertionError("bounded writer reported success")
    assert not dst.exists(), (name, dst.stat().st_size)
assert not list(root.iterdir()), "owned working name not cleaned"
"""
        p = subprocess.run([sys.executable, "-I", "-B", "-c", script, str(KB), str(self.job)],
                           capture_output=True, text=True)
        self.assertEqual(p.returncode, 0, p.stderr)

    def scene(self, before=True, after=False, rect="0 0 16 8", pid=42, observed="pass"):
        data = b"-- checks: active\n-- frames: p\n-- evidence: p active\nfunction Run(qa) end"
        scene = qa.Scenario(data, True)
        smoke, event = "info: "+scene.smoke, "info: "+scene.prefix
        pre = smoke+"probe\n"+smoke+"hook\n"+event+"ready 32 16 1 replay -1\n"
        pre += "".join(smoke+"pass "+c+"\n" for c in qa.BUILTINS)
        check = smoke+observed+" active\n"
        packet = event+"capture p 1 "+rect+" 1.0\n"
        (self.job/"game.log").write_text(pre+(check if before else "")+packet+
                                        (check if after else "")+smoke+"end\n", encoding="ascii")
        pix = bytearray((b'\xff\x00\x77\x00'+b'\x11\x77\xff\x00')*(32*16//2))
        for i,col in enumerate(scene.tags[0]):
            y,x = divmod(i,4); k=4*(32*(4*y+2)+4*x+2)
            pix[k:k+3] = bytes.fromhex(col)[::-1]
        with patch.object(frame,"grab",return_value=pix), patch.object(qa.multiprocessing,"Process", Worker):
            self.assertTrue(scene.poll(self.job,pid,time.monotonic()+3))
        result = dict(mod_sha256={"fixture":"a"*64})
        ok = scene.report(self.job,result)
        return ok,result

    def test_real_encoding_full_and_crop_each_have_capture_time_hash(self):
        ok,r = self.scene()
        self.assertTrue(ok)
        run.frame_history(self.job,r)
        row = r["frames"][0]
        self.assertEqual(r["visual"], "frames_saved_unreviewed")
        for kind in ("file","crop"):
            file=self.job/row[kind]
            self.assertTrue(file.read_bytes().endswith(b"IEND\xaeB\x60\x82"))
            self.assertEqual(row["capture_"+kind+"_sha256"],hashlib.sha256(file.read_bytes()).hexdigest())
            self.assertEqual(row[kind+"_sha256"],row["capture_"+kind+"_sha256"])
        self.assertNotEqual(row["file_sha256"],row["crop_sha256"])

    def test_crop_failure_inventories_only_acknowledged_full_as_unreviewed(self):
        # A previous output occupies the crop name. It is not ours: never
        # unlink, attribute, inspect for a receipt, or mark the run successful.
        crop=self.job/"01-p.crop.png"
        crop.write_bytes(b"another writer")
        ok,r = self.scene()
        self.assertFalse(ok)
        self.assertEqual(r["visual"],"capture_failed")
        row=r["frames"][0]
        self.assertEqual(row["status"],"frame_png_write_failed")
        self.assertIs(row.get("diagnostic_only"), True)
        self.assertNotIn("crop",row)
        self.assertEqual(crop.read_bytes(),b"another writer")
        run.frame_history(self.job,r)
        with (self.job/"review.csv").open(encoding="utf-8-sig",newline="") as stream:
            rows=list(csv.DictReader(stream))
        self.assertEqual([(x["image"],x["reviewed"],x["evidence"]) for x in rows],
                         [("01-p.png","no","diagnostic_only")])
        self.assertEqual(row["file_sha256"],row["capture_file_sha256"])

    def test_no_acknowledgement_never_adopts_an_orphan(self):
        f=self.job/"01-p.png";f.write_bytes(b"pre-existing bytes")
        ok,r=self.scene()
        self.assertFalse(ok);self.assertNotIn("file",r["frames"][0])
        run.frame_history(self.job,r)
        self.assertFalse((self.job/"review.csv").exists())
        self.assertEqual(f.read_bytes(),b"pre-existing bytes")

    def test_unrelated_file_change_is_not_reviewed_as_original_capture(self):
        ok,r=self.scene()
        self.assertTrue(ok);(self.job/r["frames"][0]["file"]).write_bytes(b"later edit")
        with self.assertRaisesRegex(run.Invalid,"frame_bytes_changed"):
            run.frame_history(self.job,r)
        self.assertFalse((self.job/"review.csv").exists())

    def test_links_describe_only_evidence_preceding_that_request(self):
        ok,r=self.scene(before=False,after=True)
        self.assertFalse(ok)
        self.assertEqual(r["assertions"]["active"],"passed")
        self.assertEqual(r["frames"][0]["checks"],{"active":"not_seen"})
        self.assertEqual(r["first_invalid_event"]["reason"],"linked_check_not_seen_at_capture")
        with (self.job/"review.csv").open("xb") as f: f.write(b"manual notes")
        with self.assertRaises(FileExistsError): run.frame_history(self.job,r)
        self.assertEqual((self.job/"review.csv").read_bytes(),b"manual notes")

    def test_killed_worker_keeps_only_the_full_ack_never_assumes_crop(self):
        class FailsAfterAck(Worker):
            exitcode = 7
        args = (42,[32,16],qa.frame_tag(42,1),self.job/"01-p.png",[0,0,16,8],time.monotonic()+3)
        def ack(pipe,*args):
            pipe.send(("full_saved","f"*64))
            pipe.send(("saved","f"*64,"a"*64))
            pipe.close()
        with patch.object(qa,"capture_frame",ack), patch.object(qa.multiprocessing,"Process",FailsAfterAck):
            self.assertEqual(qa.bounded_capture(*args),("capture_worker_failed","f"*64,None))
        class Timeout(Worker):
            def start(self):
                self.alive=True
                self.target(*self.args)
            def is_alive(self): return self.alive
            def terminate(self): self.alive=False
        with patch.object(qa,"capture_frame",ack), patch.object(qa.multiprocessing,"Process",Timeout):
            self.assertEqual(qa.bounded_capture(*args),("capture_timeout","f"*64,None))

        # Full-only capture has no intermediate crop acknowledgement, but a
        # received final acknowledgement still proves the full bytes existed.
        def full_only(pipe,*args):
            pipe.send(("saved","e"*64,None))
            pipe.close()
        for cls,reason in ((Timeout,"capture_timeout"),(FailsAfterAck,"capture_worker_failed")):
            with patch.object(qa,"capture_frame",full_only), patch.object(qa.multiprocessing,"Process",cls):
                self.assertEqual(qa.bounded_capture(*args),(reason,"e"*64,None))

    def test_closed_pipe_after_receipts_preserves_only_acknowledged_evidence(self):
        full, crop = "f"*64, "a"*64
        args = (42,[32,16],qa.frame_tag(42,1),self.job/"01-p.png",[0,0,16,8],time.monotonic()+3)
        class Reader:
            def __init__(self, packets, operation, error):
                self.packets = iter(packets)
                self.remaining = len(packets)
                self.operation, self.error = operation, error
            def __enter__(self): return self
            def __exit__(self, *exc): pass
            def poll(self):
                if not self.remaining and self.operation == "poll":
                    raise self.error
                return True
            def recv(self):
                if self.remaining:
                    self.remaining -= 1
                    return next(self.packets)
                raise self.error

        class Writer:
            def __enter__(self): return self
            def __exit__(self, *exc): pass

        # On Windows PeekNamedPipe can report ERROR_BROKEN_PIPE even after a
        # complete message was received. EOF is also valid at either read seam.
        # Neither invents a receipt for an unacknowledged PNG.
        (self.job/"01-p.png").write_bytes(b"unacknowledged")
        cases = [
            ([], "capture_worker_failed"),
            ([("full_saved",full)], ("capture_worker_failed",full,None)),
            ([("saved",full,None)], ("saved",full,None)),
            ([("full_saved",full),("saved",full,crop)], ("saved",full,crop)),
            ([("full_saved",full),"frame_png_write_failed"], ("frame_png_write_failed",full,None)),
        ]
        for op in ("poll","recv"):
            for error in (EOFError, BrokenPipeError):
                for packets,expected in cases:
                    reader=Reader(packets,op,error())
                    with self.subTest(op=op,error=error.__name__,packets=packets), \
                            patch.object(qa,"capture_frame",lambda *a: None), \
                            patch.object(qa.multiprocessing,"Process",Worker), \
                            patch.object(qa.multiprocessing,"Pipe",return_value=(reader,Writer())):
                        self.assertEqual(qa.bounded_capture(*args),expected)
            # Other read/handle faults are not ordinary end-of-stream and must
            # never be mistaken for a successful ACK or normal worker closure.
            reader=Reader([("saved",full,crop)],op,PermissionError("unexpected read failure"))
            with self.subTest(op=op,unexpected=True), \
                    patch.object(qa,"capture_frame",lambda *a: None), \
                    patch.object(qa.multiprocessing,"Process",Worker), \
                    patch.object(qa.multiprocessing,"Pipe",return_value=(reader,Writer())), \
                    self.assertRaises(PermissionError):
                qa.bounded_capture(*args)

    def test_invalid_reason_uses_only_bounded_event_categories(self):
        for newline in (b"\n", b"\r\n"):
            scene=qa.Scenario(b"-- checks: a\n-- frames: b",True)
            evil="private_field_do_not_echo"
            line=("info: "+scene.prefix+evil+" secret input").encode("utf-8")+newline
            with self.subTest(newline=newline):
                (self.job/"game.log").write_bytes(line)
                scene.poll(self.job,None,time.monotonic())
                self.assertEqual(scene.first_invalid,dict(reason="unknown_probe_event",step=1,log_byte_end=len(line)))
                self.assertNotIn(evil,str(scene.first_invalid))
                with (self.job/"game.log").open("ab") as out:
                    out.write(("info: "+scene.prefix+"capture wrong").encode("utf-8")+newline)
                scene.poll(self.job,None,time.monotonic())
                self.assertEqual(scene.first_invalid["reason"],"unknown_probe_event")

    def test_repeated_space_or_non_ascii_rect_name_has_safe_specific_reason(self):
        for name, why in (("panel","duplicate_rect_name"),("panel name","rect_field_count"),
                          ("чужое","invalid_rect_name")):
            scene=qa.Scenario(b"-- checks: a\n-- frames: b",True)
            events=["ready 32 16 1 replay -1","rect panel 0 0 9 9 1 0","rect "+name+" 0 0 9 9 1 0"]
            data="".join("info: "+scene.prefix+e+"\n" for e in events).encode()
            (self.job/"game.log").write_bytes(data)
            scene.poll(self.job,None,time.monotonic())
            self.assertTrue(scene.invalid)
            self.assertEqual(scene.first_invalid,dict(reason=why,step=1,log_byte_end=len(data)))

    def test_later_duplicate_does_not_replace_first_observation(self):
        ok,r=self.scene(before=True,after=True)
        self.assertFalse(ok)
        self.assertEqual(r["scenario_status"],"invalid_sequence")
        self.assertEqual(r["frames"][0]["checks"],{"active":"passed"})


if __name__ == "__main__":
    unittest.main()
