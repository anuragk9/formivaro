import importlib.util
from pathlib import Path
import unittest
from unittest.mock import patch

spec=importlib.util.spec_from_file_location('cleanup',Path(__file__).with_name('complete-local-account-deletion.py'))
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
ISSUER='http://localhost:8081/realms/formivaro'
SUBJECT='00000000-0000-4000-8000-000000000001'

class CleanupTest(unittest.TestCase):
    def test_confirmed_sequence(self):
        with patch.object(m,'request',side_effect=[(200,{'issuer':ISSUER}),(200,{'id':SUBJECT}),(204,None),(204,None),(404,None)]) as req:
            m.clean_identity(ISSUER,SUBJECT,'test-token')
            self.assertEqual([x.args[0] for x in req.call_args_list],['GET','GET','POST','DELETE','GET'])
    def test_mismatched_subject_blocks_delete(self):
        with patch.object(m,'request',side_effect=[(200,{'issuer':ISSUER}),(200,{'id':'wrong'})]) as req:
            with self.assertRaises(RuntimeError): m.clean_identity(ISSUER,SUBJECT,'test-token')
            self.assertEqual(req.call_count,2)
    def test_absence_requires_explicit_recovery(self):
        with patch.object(m,'request',side_effect=[(200,{'issuer':ISSUER}),(404,None)]):
            with self.assertRaises(RuntimeError): m.clean_identity(ISSUER,SUBJECT,'test-token')
    def test_revoke_failure_blocks_delete(self):
        with patch.object(m,'request',side_effect=[(200,{'issuer':ISSUER}),(200,{'id':SUBJECT}),(403,None)]) as req:
            with self.assertRaises(RuntimeError): m.clean_identity(ISSUER,SUBJECT,'test-token')
            self.assertEqual(req.call_count,3)

if __name__=='__main__': unittest.main()
