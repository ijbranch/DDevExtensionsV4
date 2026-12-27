"""Export every modified .dfm from git history as old/new file pairs for DfmNoiseMeasure.

Usage:
    python Export-DfmHistory.py <out-folder> <repo> [<repo>...] [--since YYYY-MM-DD]

For each commit that MODIFIED a .dfm ( additions, deletions and renames are not pairs ), the
file at the commit's first parent and at the commit are written byte for byte to
<out-folder>/files/<r>_<n>_old.dfm and <r>_<n>_new.dfm, and one line is added to <out-folder>/pairs.tsv:
repo, commit, date, path, old file, new file ( paths relative to <out-folder> ).  Then run:

    DfmNoiseMeasure.exe compare <out-folder>/pairs.tsv <out-folder>/detail.csv

Read-only on the repositories: it runs only `git log` and `git cat-file`, the latter once per repository ( a process per
file took minutes ), four repositories at a time.  When git fails, its own message is shown and the exit code is 1.
"""

import argparse
import os
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor


class GitError(Exception):
    """git could not do what was asked; the text says where and why."""


def git(repo, *args):
    """Runs git in a repository and returns its stdout as bytes; raises on failure."""
    done = subprocess.run(['git', '-C', repo, '-c', 'core.quotePath=false', *args],
                          capture_output=True, stdin=subprocess.DEVNULL)
    if done.returncode:
        raise GitError('%s: git %s: %s' % (repo, args[0], done.stderr.decode('utf-8', errors='replace').strip()))
    return done.stdout


class BlobReader:
    """Reads files at commits through one `git cat-file --batch`."""

    def __init__(self, repo):
        self.repo = repo
        self.errors = tempfile.TemporaryFile()  # not a pipe: nobody reads it until git has ended
        self.process = subprocess.Popen(['git', '-C', repo, 'cat-file', '--batch'],
                                        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=self.errors)

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.process.stdout.close()
        try:
            self.process.stdin.close()
        except OSError:
            pass  # git has already ended; read() reported it
        self.process.wait()
        self.errors.close()

    def ended(self, spec):
        """The error for a git that ended early, with what it said."""
        self.process.wait()
        self.errors.seek(0)
        said = self.errors.read().decode('utf-8', errors='replace').strip()
        return GitError('%s: git cat-file ended at %s: %s' % (self.repo, spec, said))

    def read(self, spec):
        """Returns the bytes of `commit:path`, or None when there is no such file."""
        try:
            self.process.stdin.write(spec.encode('utf-8') + b'\n')
            self.process.stdin.flush()
        except OSError as error:
            raise self.ended(spec) from error
        header = self.process.stdout.readline()
        if not header:
            raise self.ended(spec)
        if header.endswith(b' missing\n'):
            return None
        kind, size = header.split()[1:3]
        content = self.process.stdout.read(int(size) + 1)
        if len(content) != int(size) + 1:
            raise self.ended(spec)
        return content[:-1] if kind == b'blob' else None


def modified_dfms(repo, since):
    """Yields ( commit, date, path ) for every .dfm a commit modified, oldest first."""
    args = ['log', '--reverse', '--no-renames', '--diff-filter=M', '--name-only', '-z',
            '--format=%x01%H%x09%cs']
    if since:
        args.append('--since=' + since)
    args += ['--', '*.dfm', '*.DFM', '*.Dfm']
    out = git(repo, *args).decode('utf-8', errors='replace')
    for block in out.split('\x01')[1:]:
        header, _, rest = block.partition('\n')
        commit, date = header.strip('\x00\n ').split('\t')
        date = date.strip('\x00\n ')
        for path in rest.split('\x00'):
            path = path.strip('\n')
            if path.lower().endswith('.dfm'):
                yield commit, date, path


def export(number, repo, out, since):
    """Writes one repository's pairs; returns their pairs.tsv lines."""
    lines = []
    name = os.path.basename(os.path.normpath(repo))
    with BlobReader(repo) as blobs:
        for commit, date, path in modified_dfms(repo, since):
            old = blobs.read(commit + '^:' + path)
            new = blobs.read(commit + ':' + path)
            if old is None or new is None:
                continue  # a root commit, or the path is missing in the first parent of a merge
            names = ['files/%03d_%05d_%s.dfm' % (number, len(lines) + 1, side) for side in ('old', 'new')]
            for file_name, content in zip(names, (old, new)):
                with open(os.path.join(out, file_name), 'wb') as f:
                    f.write(content)
            lines.append('\t'.join([name, commit[:10], date, path, *names]) + '\n')
    return name, lines


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument('out')
    parser.add_argument('repos', nargs='+')
    parser.add_argument('--since', default='')
    args = parser.parse_args()

    os.makedirs(os.path.join(args.out, 'files'), exist_ok=True)
    total = 0
    try:
        with open(os.path.join(args.out, 'pairs.tsv'), 'w', encoding='utf-8', newline='\r\n') as pairs, \
                ThreadPoolExecutor(4) as pool:
            pairs.write('repo\tcommit\tdate\tpath\told\tnew\n')
            jobs = [pool.submit(export, n, repo, args.out, args.since) for n, repo in enumerate(args.repos, 1)]
            for job in jobs:
                name, lines = job.result()
                pairs.writelines(lines)
                total += len(lines)
                print('%-32s %5d pairs' % (name, len(lines)), flush=True)
    except GitError as error:
        print('ERROR', error)
        return 1
    print('Total %d pairs in %s' % (total, os.path.join(args.out, 'pairs.tsv')))
    return 0


if __name__ == '__main__':
    sys.exit(main())
