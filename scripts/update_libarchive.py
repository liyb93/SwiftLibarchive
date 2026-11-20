#!/usr/bin/env python3
"""Prepare a stable libarchive update; never commit, push, or build locally."""

import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import tarfile
import tempfile
from urllib.request import Request, urlopen


ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'Sources/libarchive_src'
RELEASE_API = 'https://api.github.com/repos/libarchive/libarchive/releases/latest'


def version_tuple(version):
    if not isinstance(version, str) or not re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+', version):
        raise ValueError(f'Invalid stable version: {version!r}')
    return tuple(map(int, version.split('.')))


def replace_once(text, pattern, replacement):
    result, count = re.subn(pattern, lambda _: replacement, text, flags=re.MULTILINE)
    if count != 1:
        raise ValueError(f'Expected exactly one match for {pattern!r}, found {count}')
    return result


def latest_release():
    headers = {'Accept': 'application/vnd.github+json', 'User-Agent': 'SwiftLibarchive-updater'}
    if os.environ.get('GH_TOKEN'):
        headers['Authorization'] = f'Bearer {os.environ["GH_TOKEN"]}'
    with urlopen(Request(RELEASE_API, headers=headers), timeout=60) as response:
        release = json.load(response)
    tag = release['tag_name']
    if release['draft'] or release['prerelease'] or not re.fullmatch(r'v[0-9]+\.[0-9]+\.[0-9]+', tag):
        raise ValueError('Latest release is not a supported stable vX.Y.Z release')
    return release


def prepare_update(root, archive, version, digest):
    """Validate and stage the update before changing the checkout."""
    source = root / 'Sources/libarchive_src'
    major, minor, patch = version_tuple(version)
    with tempfile.TemporaryDirectory(prefix='libarchive-stage-') as temporary:
        stage = Path(temporary)
        with tarfile.open(archive, 'r:xz') as package:
            package.extractall(stage, filter='data')
        updated = stage / f'libarchive-{version}'
        core = updated / 'libarchive'
        header = (core / 'archive.h').read_text()
        if not re.search(rf'^#define\s+ARCHIVE_VERSION_ONLY_STRING\s+"{re.escape(version)}"$', header, re.MULTILINE):
            raise ValueError('Downloaded header does not match the release version')

        old_files = {p.name for p in (source / 'libarchive').glob('*.c')}
        new_files = {p.name for p in core.glob('*.c')}
        if old_files != new_files:
            raise ValueError(f'C source inventory changed; review Package.swift first. '
                             f'Added: {sorted(new_files - old_files)}; removed: {sorted(old_files - new_files)}')
        manifest = (root / 'Package.swift').read_text()
        source_list = manifest.split('sources: [', 1)[1].split(']', 1)[0]
        for name in re.findall(r'"([^\"]+\.c)"', source_list):
            if not (core / name).is_file():
                raise ValueError(f'Package.swift references a missing source: {name}')

        for local_patch in sorted((root / 'scripts/libarchive-patches').glob('*.patch')):
            subprocess.run(['git', 'apply', '--check', str(local_patch)], cwd=updated, check=True)
            subprocess.run(['git', 'apply', str(local_patch)], cwd=updated, check=True)

        config = (source / 'libarchive/config.h').read_text()
        number = major * 1000000 + minor * 1000 + patch
        for macro, value in [('LIBARCHIVE_VERSION_NUMBER', str(number)),
                             ('LIBARCHIVE_VERSION_STRING', f'"{version}"'),
                             ('VERSION', f'"{version}"')]:
            config = replace_once(config, rf'^#define {macro} .+$', f'#define {macro} {value}')
        (core / 'config.h').write_text(config)
        shutil.copy2(source / 'libarchive/module.modulemap', core / 'module.modulemap')

        readme = replace_once((root / 'README.md').read_text(),
                              r'当前固定使用 \*\*[0-9.]+ 稳定版\*\*', f'当前固定使用 **{version} 稳定版**')
        notes = (root / 'LIBARCHIVE.md').read_text()
        notes = replace_once(notes, r'^- 版本：.*$', f'- 版本：**{version}**（稳定版，tag `v{version}`）。')
        notes = replace_once(notes, r'^- 官方源码包：.*$',
                             f'- 官方源码包：https://github.com/libarchive/libarchive/releases/download/v{version}/libarchive-{version}.tar.xz')
        notes = replace_once(notes, r'^- 下载包 SHA-256：.*$', f'- 下载包 SHA-256：`{digest}`。')
        notes = replace_once(notes, r'版本宏同步为 [0-9.]+。', f'版本宏同步为 {version}。')

        shutil.rmtree(source)
        shutil.copytree(updated, source)
        (root / 'README.md').write_text(readme)
        (root / 'LIBARCHIVE.md').write_text(notes)


def main():
    header = (SOURCE / 'libarchive/archive.h').read_text()
    current = re.search(r'^#define\s+ARCHIVE_VERSION_ONLY_STRING\s+"([0-9.]+)"', header, re.MULTILINE).group(1)
    release = latest_release()
    version = release['tag_name'][1:]
    if version_tuple(version) <= version_tuple(current):
        print(f'Already current: {current}; latest stable: {version}')
        return

    name = f'libarchive-{version}.tar.xz'
    asset = next(asset for asset in release['assets'] if asset['name'] == name)
    url = f'https://github.com/libarchive/libarchive/releases/download/v{version}/{name}'
    if asset['browser_download_url'] != url:
        raise ValueError('Unexpected release asset URL')
    with tempfile.TemporaryDirectory(prefix='libarchive-download-') as temporary:
        archive = Path(temporary) / name
        with urlopen(url, timeout=60) as response, archive.open('wb') as output:
            shutil.copyfileobj(response, output)
        digest = hashlib.sha256(archive.read_bytes()).hexdigest()
        expected = asset.get('digest')
        if expected and expected != f'sha256:{digest}':
            raise ValueError('Release asset SHA-256 mismatch')
        prepare_update(ROOT, archive, version, digest)

    print(f'Prepared libarchive {current} -> {version}; SHA-256: {digest}')
    if os.environ.get('GITHUB_OUTPUT'):
        with open(os.environ['GITHUB_OUTPUT'], 'a') as output:
            output.write(f'updated=true\nversion={version}\nsha256={digest}\n')


if __name__ == '__main__':
    main()
