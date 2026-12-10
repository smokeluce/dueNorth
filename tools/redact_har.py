#!/usr/bin/env python
# Usage: python tools/redact_har.py in.har out.txt ["extra string to scrub" ...]
# Extra strings (card number, your name, email) get replaced everywhere.
from __future__ import unicode_literals
import io, json, re, sys

SECRET_HEADERS = ('cookie', 'set-cookie', 'authorization', 'x-csrf-token',
                  'x-xsrf-token', 'csrf', 'token', 'session')
SKIP_HEADERS = ('user-agent', 'accept-encoding', 'accept-language', 'sec-', 'dnt',
                'referer', 'origin', 'pragma', 'cache-control', 'connection')
SECRET_KEYS = r'pin|pass(word)?|barcode|card|user(name)?|email|token|csrf|session|auth|name'
KEY_RE = re.compile(r'^(%s)$' % SECRET_KEYS, re.I)
QUERY_RE = re.compile(r'([?&](?:%s)=)[^&#]*' % SECRET_KEYS, re.I)
JSON_KV_RE = re.compile(r'("(?:%s)"\s*:\s*)"[^"]*"' % SECRET_KEYS, re.I)
MAX_BODY = 3000

src, dst = sys.argv[1], sys.argv[2]
extras = [e for e in sys.argv[3:] if e]

def scrub(text):
    text = QUERY_RE.sub(r'\1REDACTED', text)
    text = JSON_KV_RE.sub(r'\1"REDACTED"', text)
    for e in extras:
        text = text.replace(e, 'REDACTED')
    return text

def header_lines(headers):
    out = []
    for h in headers:
        name = h.get('name', '')
        low = name.lower()
        if low.startswith(':') or any(low.startswith(s) for s in SKIP_HEADERS):
            continue
        value = 'REDACTED' if any(s in low for s in SECRET_HEADERS) else scrub(h.get('value', ''))
        out.append('    %s: %s' % (name, value))
    return out

with io.open(src, 'r', encoding='utf-8') as f:
    har = json.load(f)

lines = []
for e in har['log']['entries']:
    req, resp = e['request'], e['response']
    url = req['url']
    if 'bibliocommons' not in url:
        continue
    mime = (resp.get('content', {}).get('mimeType') or '').lower()
    if mime.startswith(('image/', 'font/', 'text/css')) or 'javascript' in mime:
        continue

    lines.append('=' * 70)
    lines.append('%s %s' % (req['method'], scrub(url)))
    lines.append('  request headers:')
    lines.extend(header_lines(req.get('headers', [])))

    post = req.get('postData')
    if post:
        if post.get('params'):
            body = '&'.join('%s=%s' % (p['name'], 'REDACTED' if KEY_RE.match(p['name']) else p.get('value', ''))
                            for p in post['params'])
        else:
            body = scrub(post.get('text', ''))
        lines.append('  request body (%s):' % post.get('mimeType', ''))
        lines.append('    ' + body[:MAX_BODY])

    lines.append('  response: %s %s' % (resp['status'], mime))
    lines.extend(header_lines([h for h in resp.get('headers', [])
                               if h.get('name', '').lower() in ('location', 'content-type', 'set-cookie')]))
    text = resp.get('content', {}).get('text') or ''
    if text:
        lines.append('  response body (first %d chars):' % MAX_BODY)
        lines.append('    ' + scrub(text)[:MAX_BODY])

with io.open(dst, 'w', encoding='utf-8') as f:
    f.write('\n'.join(lines) + '\n')
print('wrote %s (%d lines)' % (dst, len(lines)))
