"""Publish a complete private job artifact once; never replace an existing destination."""
import errno
import os
from pathlib import Path
import tempfile


def write_chunks(path, chunks):
    # The temporary and final names share a directory/filesystem. Only the
    # final name is evidence. Do not recover, replace, or guess files by glob.
    fd, name = tempfile.mkstemp(dir=path.parent, prefix=".faf-qa-write-", suffix=".tmp")
    temporary = Path(name)
    identity = os.fstat(fd)
    try:
        with os.fdopen(fd, "wb") as out:
            for chunk in chunks:
                if out.write(chunk) != len(chunk):
                    raise OSError(errno.EIO, "short artifact write")
            out.flush()
            os.fsync(out.fileno())
        if not os.path.samestat(identity, temporary.lstat()):
            raise OSError(errno.EIO, "temporary artifact changed")
        if os.name == "nt":
            os.rename(temporary, path)  # Windows refuses an existing destination
        else:
            os.link(temporary, path)  # POSIX rename would replace it
    finally:
        try:
            if os.path.samestat(identity, temporary.lstat()):
                temporary.unlink()
        except FileNotFoundError:
            pass


def write_new(path, data):
    write_chunks(path, (data,))
