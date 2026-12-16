#!/usr/bin/env python3
"""Stage a CI-verified APK in the configured release bucket and register it."""
import json
import os
from pathlib import Path
from urllib.parse import urlparse
from urllib.request import HTTPRedirectHandler, Request, build_opener

import boto3
from botocore.exceptions import ClientError

metadata = json.loads(Path('release-metadata.json').read_text())
digest = metadata['sha256']
key = f'direct/{digest}.apk'
bucket = os.environ['RELEASE_R2_BUCKET']
endpoint = os.environ['RELEASE_R2_ENDPOINT']
api = os.environ['RELEASE_API_ORIGIN'].rstrip('/')
for value in (endpoint, api):
    parsed = urlparse(value)
    if parsed.scheme != 'https' or not parsed.hostname or parsed.username or parsed.password or parsed.path not in ('', '/') or parsed.query or parsed.fragment:
        raise SystemExit('Release endpoints must be HTTPS origins')
client = boto3.client('s3', endpoint_url=endpoint, region_name='auto',
                      aws_access_key_id=os.environ['RELEASE_R2_ACCESS_KEY_ID'],
                      aws_secret_access_key=os.environ['RELEASE_R2_SECRET_ACCESS_KEY'])
try:
    with open('build/app/outputs/flutter-apk/app-release.apk', 'rb') as apk:
        client.put_object(Bucket=bucket, Key=key, Body=apk, ContentType='application/vnd.android.package-archive',
                          Metadata={'sha256': digest}, IfNoneMatch='*')
except ClientError as error:
    if error.response['ResponseMetadata']['HTTPStatusCode'] != 412:
        raise
    obj = client.head_object(Bucket=bucket, Key=key)
    if obj['ContentLength'] != metadata['sizeBytes'] or obj.get('Metadata', {}).get('sha256') != digest:
        raise SystemExit('Existing release object does not match verified APK')

metadata['minSupportedBuild'] = int(os.environ['RELEASE_MINIMUM_SUPPORTED_BUILD'])
metadata['releaseNotes'] = os.environ.get('RELEASE_NOTES', '')
request = Request(f'{api}/api/v1/internal/app-releases', data=json.dumps(metadata).encode(), method='POST',
                  headers={'Content-Type': 'application/json', 'X-Release-Ingest-Token': os.environ['RELEASE_INGEST_TOKEN']})
class RejectRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None

with build_opener(RejectRedirects()).open(request, timeout=30) as response:
    result = json.load(response)
if result.get('status') != 'success' or result.get('data', {}).get('status') != 'verified':
    raise SystemExit('Release staging failed')
print(f"Verified release staged: {result['data']['id']}")
