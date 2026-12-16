#!/usr/bin/env python3
"""Verify a signed universal APK before it is offered to patients."""
import argparse
import hashlib
import json
import re
import subprocess
from pathlib import Path


def verify(apk, aapt, apksigner, expected_package, expected_signer, minimum_build):
    badging = subprocess.run([aapt, 'dump', 'badging', str(apk)], check=True, capture_output=True, text=True).stdout
    signature = subprocess.run([apksigner, 'verify', '--verbose', '--print-certs', str(apk)], check=True, capture_output=True, text=True).stdout
    package = re.search(r"^package: name='([^']+)' versionCode='(\d+)' versionName='([^']*)'", badging, re.MULTILINE)
    sdk = re.search(r"^sdkVersion:'(\d+)'", badging, re.MULTILINE)
    signer = re.findall(r'^(?:Signer #\d+|V\d+(?:\.\d+)? Signer(?: #\d+)?):? certificate SHA-256 digest: ([a-fA-F0-9:]+)$', signature, re.MULTILINE)
    signer_count = re.search(r'^Number of signers: (\d+)$', signature, re.MULTILINE)
    normalized = lambda value: value.replace(':', '').lower()
    if not package or not sdk or package.group(1) != expected_package:
        raise ValueError('APK package metadata does not match the expected app')
    if int(package.group(2)) <= minimum_build:
        raise ValueError('APK versionCode must be newer than the installed baseline')
    if (not signer or (signer_count and signer_count.group(1) != '1') or
            any(normalized(value) != normalized(expected_signer) for value in signer)):
        raise ValueError('APK signing certificate does not match the approved signer')
    digest = hashlib.sha256()
    with apk.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            digest.update(block)
    return {'packageId': package.group(1), 'versionCode': int(package.group(2)),
            'versionName': package.group(3), 'minSdk': int(sdk.group(1)),
            'sizeBytes': apk.stat().st_size, 'sha256': digest.hexdigest(),
            'signerSha256': normalized(signer[0])}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('apk', type=Path)
    parser.add_argument('--aapt', required=True)
    parser.add_argument('--apksigner', required=True)
    parser.add_argument('--package', default='com.drhair')
    parser.add_argument('--signer', required=True)
    parser.add_argument('--minimum-build', required=True, type=int)
    args = parser.parse_args()
    print(json.dumps(verify(args.apk, args.aapt, args.apksigner, args.package, args.signer, args.minimum_build), indent=2))


if __name__ == '__main__':
    main()
