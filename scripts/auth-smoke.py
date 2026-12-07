#!/usr/bin/env python3
"""Local developer-only browser PKCE flow. Tokens stay in memory; no secrets printed."""
import base64
import hashlib
import http.server
import json
import secrets
import time
import urllib.parse
import urllib.request
import urllib.error
import webbrowser

ISSUER = 'http://localhost:8081/realms/formivaro'
API = 'http://127.0.0.1:8082/api/v1'
CLIENT = 'formivaro-local-cli'
REDIRECT = 'http://127.0.0.1:8765/callback'
verifier = secrets.token_urlsafe(64)
challenge = base64.urlsafe_b64encode(hashlib.sha256(verifier.encode()).digest()).decode().rstrip('=')
state = secrets.token_urlsafe(32)
result = {}

class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass  # Never log the authorization code or state.
    def do_GET(self):
        parsed = urllib.parse.urlsplit(self.path)
        query = urllib.parse.parse_qs(parsed.query)
        if parsed.path != '/callback' or query.get('state') != [state]:
            self.send_error(400, 'Invalid callback')
            return
        result['code'] = query.get('code', [None])[0]
        result['done'] = True
        self.send_response(200)
        self.send_header('Content-Type', 'text/plain; charset=utf-8')
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        self.wfile.write(b'Return to your terminal. Authentication test continues there.')

def call(url, method='GET', token=None, form=None):
    headers = {'Accept': 'application/json'}
    if token:
        headers['Authorization'] = 'Bearer ' + token
    data = urllib.parse.urlencode(form).encode() if form is not None else None
    with urllib.request.urlopen(urllib.request.Request(url, data=data, headers=headers, method=method), timeout=20) as response:
        return json.load(response)

def expect_401(token=None):
    try:
        call(API + '/me', token=token)
    except urllib.error.HTTPError as exc:
        if exc.code == 401:
            return
        raise RuntimeError(f'Expected HTTP 401, got {exc.code}') from None
    raise RuntimeError('Unauthenticated request unexpectedly succeeded')

def main():
    expect_401()
    expect_401('invalid-token')
    url = ISSUER + '/protocol/openid-connect/auth?' + urllib.parse.urlencode({
        'client_id': CLIENT, 'redirect_uri': REDIRECT, 'response_type': 'code',
        'scope': 'openid', 'state': state, 'code_challenge': challenge, 'code_challenge_method': 'S256',
        'prompt': 'login'})
    with http.server.HTTPServer(('127.0.0.1', 8765), Handler) as server:
        server.timeout = 1
        print('Sign in with your local test user in the browser. Callback expires in 180 seconds.')
        if not webbrowser.open(url):
            print('Could not open browser automatically. Open this authorization URL locally:', url)
        deadline = time.monotonic() + 180
        while not result.get('done') and time.monotonic() < deadline:
            server.handle_request()
    if not result.get('code'):
        raise RuntimeError('Authorization did not complete')
    tokens = call(ISSUER + '/protocol/openid-connect/token', 'POST', form={
        'grant_type': 'authorization_code', 'client_id': CLIENT, 'code': result['code'],
        'redirect_uri': REDIRECT, 'code_verifier': verifier})
    token = tokens['access_token']
    a = call(API + '/me/provision', 'POST', token)
    b = call(API + '/me/provision', 'POST', token)
    c = call(API + '/me', token=token)
    if a['id'] != b['id'] or a['id'] != c['id'] or c['adultVerified'] is not False:
        raise RuntimeError('Unexpected account provisioning response; use a fresh local test account')
    print('PASS: anonymous/invalid token denied, browser PKCE, stable account ID, private profile, adult gate pending.')
    print(json.dumps(c, indent=2))

if __name__ == '__main__':
    try:
        main()
    except urllib.error.HTTPError as exc:
        raise SystemExit(f'HTTP {exc.code}; review backend and Keycloak setup (do not share tokens).') from None
