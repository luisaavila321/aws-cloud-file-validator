import hashlib
import json
import os
from pathlib import PurePosixPath
from urllib.parse import unquote_plus

MAX_SIZE = 5 * 1024 * 1024
ALLOWED = {'.txt', '.csv', '.json', '.pdf'}

def validate(key, size, body=None):
    reasons = []
    if PurePosixPath(key).suffix.lower() not in ALLOWED:
        reasons.append('Unsupported extension')
    if size == 0 or size > MAX_SIZE:
        reasons.append('File size outside allowed range')
    if body is not None and len(body) != size:
        reasons.append('Size mismatch')
    return {'file': key, 'size_bytes': size, 'status': 'rejected' if reasons else 'accepted', 'reasons': reasons, 'sha256': hashlib.sha256(body).hexdigest() if body is not None else None}

def handler(event, context):
    import boto3
    s3 = boto3.client('s3')
    reports = []
    for record in event.get('Records', []):
        bucket = record['s3']['bucket']['name']
        obj = record['s3']['object']
        key = unquote_plus(obj['key'])
        args = {'Bucket': bucket, 'Key': key}
        if obj.get('versionId'):
            args['VersionId'] = obj['versionId']
        size = s3.head_object(**args)['ContentLength']
        body = None
        if size <= MAX_SIZE:
            stream = s3.get_object(**args)['Body']
            try:
                body = stream.read(MAX_SIZE + 1)
            finally:
                stream.close()
        report = validate(key, size, body)
        report_key = 'reports/' + key.removeprefix('uploads/') + '.json'
        s3.put_object(Bucket=bucket, Key=report_key, Body=json.dumps(report, indent=2).encode(), ContentType='application/json')
        print(json.dumps(report))
        reports.append(report)
    return reports
