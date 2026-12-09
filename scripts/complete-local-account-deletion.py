#!/usr/bin/env python3
"""Local Docker-only operator helper. Never run against a production identity service."""
import argparse
import getpass
import json
from pathlib import Path
import subprocess
import sys
from urllib.error import HTTPError, URLError
from urllib.parse import urlencode
from urllib.request import Request, build_opener, HTTPRedirectHandler, ProxyHandler
from uuid import UUID

ISSUERS = {'http://localhost:8081/realms/formivaro', 'http://127.0.0.1:8081/realms/formivaro'}

class NoRedirect(HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None

OPENER = build_opener(ProxyHandler({}), NoRedirect())

def psql(sql):
    result = subprocess.run(['docker','compose','exec','-T','postgres','psql','-X','-qAt',
                             '-v','ON_ERROR_STOP=1','-U','formivaro','-d','formivaro'],
                            input=sql, text=True, capture_output=True, timeout=30)
    if result.returncode:
        raise RuntimeError('Local PostgreSQL query failed; verify Docker and database. No SQL result trusted.')
    return result.stdout.strip()

def pending(account):
    # UUID has already been parsed and canonicalised; no arbitrary SQL input.
    rows=json.loads(psql(f"""select coalesce(json_agg(json_build_object('issuer',s.issuer,'subject',s.subject)),'[]'::json)
      from identity.user_account u join identity.identity_subject s on s.user_id=u.id
      where u.id='{account}'::uuid and u.status='DELETING';"""))
    if len(rows)!=1 or rows[0]['issuer'] not in ISSUERS:
        raise RuntimeError('Expected exactly one pending identity in the local Formivaro realm.')
    return rows[0]['issuer'], str(UUID(rows[0]['subject']))

def request(method,url,token=None,form=None):
    headers={'Accept':'application/json'}
    if token: headers['Authorization']='Bearer '+token
    data=None
    if form is not None:
        headers['Content-Type']='application/x-www-form-urlencoded'
        data=urlencode(form).encode()
    try:
        with OPENER.open(Request(url,data=data,headers=headers,method=method),timeout=15) as r:
            raw=r.read(256001)
            if len(raw)>256000: raise RuntimeError('Unexpectedly large Keycloak response.')
            return r.status, json.loads(raw) if raw else None
    except HTTPError as e:
        return e.code,None
    except URLError:
        raise RuntimeError('Local Keycloak unreachable; no completion recorded.') from None

def clean_identity(issuer,subject,token,allow_absent=False):
    code,discovery=request('GET',issuer+'/.well-known/openid-configuration')
    if code!=200 or not isinstance(discovery,dict) or discovery.get('issuer')!=issuer:
        raise RuntimeError('Issuer discovery mismatch; refusing cleanup.')
    url=issuer.rsplit('/realms/',1)[0]+'/admin/realms/formivaro/users/'+subject
    code,user=request('GET',url,token)
    if code==404 and allow_absent:
        # Only after the operator independently checked the exact realm and UUID.
        return
    if code!=200 or not isinstance(user,dict) or user.get('id')!=subject:
        raise RuntimeError('Cannot verify exact user. If already absent, independently verify and use --already-absent.')
    code,_=request('POST',url+'/logout',token)
    if code!=204: raise RuntimeError('Session revocation not confirmed; retry after checking Keycloak.')
    code,_=request('DELETE',url,token)
    if code!=204: raise RuntimeError('Identity deletion not confirmed; check Keycloak before retrying.')
    code,_=request('GET',url,token)
    if code!=404: raise RuntimeError('Identity absence not confirmed; application remains DELETING.')

def complete(account,issuer,subject):
    if pending(account)!=(issuer,subject):
        raise RuntimeError('Pending mapping changed; refusing to mark completion.')
    # Issuer is whitelisted and subject and account are canonical UUIDs.
    result=psql(f"""update identity.user_account u set status='DELETED',updated_at=now(),version=version+1
        where u.id='{account}'::uuid and u.status='DELETING'
        and (select count(*) from identity.identity_subject s where s.user_id=u.id)=1
        and exists(select 1 from identity.identity_subject s where s.user_id=u.id and s.issuer='{issuer}' and s.subject='{subject}')
        returning u.id;""")
    if result!=account: raise RuntimeError('Database completion not confirmed; verify pending status.')


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--account',required=True,type=UUID,help='Application user UUID (not Keycloak subject).')
    parser.add_argument('--apply',action='store_true',help='Irreversible cleanup; default only previews.')
    parser.add_argument('--client-id',help='Dedicated local service-account client with scoped manage-users permissions.')
    parser.add_argument('--already-absent',action='store_true',help='Recovery only: independently verify exact user absent in the local realm first.')
    args=parser.parse_args()
    if not Path('docker-compose.yml').is_file() or not Path('services/backend-spring-boot').is_dir():
        raise RuntimeError('Run from the local Formivaro repository root.')
    account=str(args.account)
    issuer,subject=pending(account)
    print(f'Pending application account: {account}\nLocal issuer: {issuer}\nKeycloak subject: {subject}')
    if not args.apply:
        print('Preview only. No identity or database changes.');return
    if not args.client_id or args.client_id in ('admin-cli','account','account-console','formivaro-mobile'):
        raise RuntimeError('A dedicated local cleanup service-account client is required.')
    print('Only use a disposable local test account. Independently check the UUID and realm in Keycloak.')
    if args.already_absent:
        print('Recovery mode: confirm the exact UUID is already absent in the local admin console.')
    if input('Type DELETE '+account+' to continue: ')!='DELETE '+account:
        raise RuntimeError('Confirmation did not match; no changes made.')
    secret=getpass.getpass('Local service-account client secret: ')
    code,body=request('POST',issuer+'/protocol/openid-connect/token',form={'grant_type':'client_credentials','client_id':args.client_id,'client_secret':secret})
    del secret
    if code!=200 or not isinstance(body,dict) or not isinstance(body.get('access_token'),str):
        raise RuntimeError('Could not obtain scoped admin token.')
    # Recheck exact pending mapping immediately before irreversible operation.
    if pending(account)!=(issuer,subject): raise RuntimeError('Pending account mapping changed.')
    clean_identity(issuer,subject,body['access_token'],args.already_absent)
    complete(account,issuer,subject)
    print('Local identity cleanup recorded. Restricted tombstone retained; backup/provider cleanup is not included.')

if __name__=='__main__':
    try: main()
    except (RuntimeError,ValueError,KeyError,TypeError,subprocess.TimeoutExpired,EOFError,KeyboardInterrupt) as e:
        # Avoid printing credentials, response bodies or tracebacks containing sensitive data.
        print(str(e) if isinstance(e,RuntimeError) else 'Operation stopped. Verify the pending account state before retrying.',file=sys.stderr)
        sys.exit(1)
