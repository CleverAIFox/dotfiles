"""scripts/hermes-bench/bench.py 시험 (#43): 문장 나누기의 동작과 속도, 줄바꿈 든 헤더 거르기.

쓰는 법: python3 -I tests/hermes_bench_test.py   (pre-commit이 bench.py나 이 파일이 바뀌면 돌린다)
"""

import importlib.util
import os
import random
import re
import sys
import time
import unittest

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_spec = importlib.util.spec_from_file_location("bench", os.path.join(ROOT, "scripts", "hermes-bench", "bench.py"))
bench = importlib.util.module_from_spec(_spec)
_argv, sys.argv = sys.argv, ["bench.py"]  # bench.py는 불러올 때 sys.argv로 묶음을 고른다
try:
    _spec.loader.exec_module(bench)
finally:
    sys.argv = _argv

# 바꾸기 전의 정규식. split_sentences는 이것과 같은 결과를 내야 한다.
OLD = re.compile(r"(?<=[.!?。])\s+(?=[^\d(\s])|\n+")


class SplitSentences(unittest.TestCase):
    def test_keeps_abbreviation_and_clause(self):
        self.assertEqual(bench.split_sentences("GDPR Art. 4 defines it. Next one"), ["GDPR Art. 4 defines it.", "Next one"])
        self.assertEqual(bench.split_sentences("제3조. (1) 구청장은 정한다. 다음"), ["제3조. (1) 구청장은 정한다.", "다음"])

    def test_newlines_and_trailing(self):
        self.assertEqual(bench.split_sentences("a.\n\nb\nc. "), ["a.", "b", "c. "])
        self.assertEqual(bench.split_sentences(""), [""])

    def test_same_as_old_regex(self):
        rng = random.Random(43)
        alphabet = ["a", "가", "1", "(", ".", "!", "?", "。", " ", "\t", "\n", "\u3000", "\u0663"]
        for _ in range(20000):
            text = "".join(rng.choice(alphabet) for _ in range(rng.randint(0, 30)))
            self.assertEqual(bench.split_sentences(text), OLD.split(text), repr(text))

    def test_200k_spaces_under_one_second(self):
        for tail in ("1", "x", "", "\n"):
            text = "끝." + " " * 200_000 + tail
            t = time.perf_counter()
            bench.split_sentences(text)
            self.assertLess(time.perf_counter() - t, 1.0, repr(tail))
        text = ". " * 100_000
        t = time.perf_counter()
        bench.split_sentences(text)
        self.assertLess(time.perf_counter() - t, 1.0)


class CleanHeaders(unittest.TestCase):
    def test_drops_line_breaks_and_skip(self):
        items = [
            ("Content-Type", "application/json"),
            ("X-Bad", "a\r\nSet-Cookie: x=1"),
            ("X-Bad2", "a\nb"),
            ("X-Evil\r\nSet-Cookie", "v"),
            ("Content-Length", "10"),
        ]
        self.assertEqual(bench.clean_headers(items, ("content-length",)), [("Content-Type", "application/json")])


if __name__ == "__main__":
    unittest.main()
