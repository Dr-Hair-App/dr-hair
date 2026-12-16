import importlib.util
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

spec = importlib.util.spec_from_file_location('verify_release_apk', Path(__file__).parents[2] / 'scripts/verify_release_apk.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class Result:
    def __init__(self, stdout):
        self.stdout = stdout


class VerifyReleaseTests(unittest.TestCase):
    def test_approved_apk_and_rejection_cases(self):
        with tempfile.TemporaryDirectory() as directory:
            apk = Path(directory) / 'app.apk'
            apk.write_bytes(b'apk bytes')
            badging = "package: name='com.drhair' versionCode='14' versionName='1.1.1'\nsdkVersion:'24'\n"
            signature = 'Signer #1 certificate SHA-256 digest: ' + 'ab' * 32 + '\n'
            def check(output, cert, baseline=13):
                with patch.object(module.subprocess, 'run', side_effect=[Result(output), Result(cert)]):
                    return module.verify(apk, 'aapt', 'apksigner', 'com.drhair', 'ab' * 32, baseline)
            self.assertEqual(check(badging, signature)['versionCode'], 14)
            v2_signature = 'Number of signers: 1\nV2 Signer: certificate SHA-256 digest: ' + 'ab' * 32 + '\n'
            self.assertEqual(check(badging, v2_signature)['versionCode'], 14)
            with self.assertRaises(ValueError):
                check(badging, v2_signature.replace('Number of signers: 1', 'Number of signers: 2'))
            with self.assertRaises(ValueError):
                check(badging.replace('com.drhair', 'other'), signature)
            with self.assertRaises(ValueError):
                check(badging, signature.replace('ab', 'cd'))
            with self.assertRaises(ValueError):
                check(badging, signature, 14)


if __name__ == '__main__':
    unittest.main()
