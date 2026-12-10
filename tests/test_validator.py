import unittest
import hashlib
from src.lambda_function import validate, MAX_SIZE

class ValidatorTests(unittest.TestCase):
    def test_valid(self):
        self.assertEqual(validate('a.txt', 3, b'abc')['status'], 'accepted')
    def test_hash(self):
        self.assertEqual(validate('a.txt', 3, b'abc')['sha256'], hashlib.sha256(b'abc').hexdigest())
    def test_extension(self):
        self.assertEqual(validate('a.exe', 3, b'abc')['status'], 'rejected')
    def test_empty(self):
        self.assertEqual(validate('a.txt', 0, b'')['status'], 'rejected')
    def test_large(self):
        self.assertEqual(validate('a.txt', MAX_SIZE+1)['status'], 'rejected')
    def test_mismatch(self):
        self.assertEqual(validate('a.txt', 4, b'abc')['status'], 'rejected')
