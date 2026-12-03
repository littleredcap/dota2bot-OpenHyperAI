"""Exercise the real clock CLI against missing and displaced heartbeat records."""
import json
import shutil
import subprocess
import tempfile
import unittest
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SHELL = shutil.which('pwsh') or shutil.which('powershell')


@unittest.skipUnless(SHELL, 'PowerShell is required for the client clock CLI')
class ClockTest(unittest.TestCase):
    def read_clock(self, text, speed=False):
        with tempfile.TemporaryDirectory() as folder:
            log = Path(folder) / 'console.fixture.log'
            log.write_text(text, encoding='utf8')
            args = [SHELL, '-NoProfile', '-File', str(ROOT / 'scripts/watch-side15-clock.ps1'),
                    '-Log', str(log), '-Target', '600', '-WaitSeconds', '0']
            if speed:
                args.append('-MeasureSpeed')
            result = subprocess.run(args, capture_output=True, text=True, encoding='utf-8-sig',
                                    check=True, timeout=10)
            return json.loads(result.stdout)

    def test_clock_behind_noise_still_reaches_cutoff(self):
        data = ('12/04 06:30:30 [VScript] [OHA side15 clock] 600.000 p=0 lane=3\n'
                + '12/04 06:30:31 [InputSystem] Processing SDL events\n' * 6000)
        got = self.read_clock(data)
        self.assertEqual(got['gameSeconds'], 600)
        self.assertTrue(got['due'])
        self.assertFalse(got['ended'])

    def test_latest_clock_and_disconnect_are_independent(self):
        data = ('12/04 06:26:40 [VScript] [OHA side15 clock] 0.200 p=0 lane=3\n'
                '12/04 06:27:40 [VScript] [OHA side15 clock] 120.200 p=0 lane=3\n'
                '12/04 06:27:41 NETWORK_DISCONNECT_DISCONNECT_BY_USER\n'
                + '12/04 06:27:42 [InputSystem] Processing SDL events\n' * 6000)
        got = self.read_clock(data, speed=True)
        self.assertEqual(got['gameSeconds'], 120.2)
        self.assertTrue(got['ended'])
        self.assertFalse(got['due'])
        self.assertEqual(got['speedSample']['effectiveSpeed'], 2)

    def test_missing_clock_is_unknown(self):
        got = self.read_clock('unrelated noise\n' * 30000, speed=True)
        self.assertIsNone(got['gameSeconds'])
        self.assertFalse(got['due'])
        self.assertIsNone(got['speedSample'])

    def test_empty_log_is_unknown(self):
        got = self.read_clock('', speed=True)
        self.assertIsNone(got['gameSeconds'])
        self.assertFalse(got['due'])

    def test_heartbeat_crossing_a_reader_boundary(self):
        heartbeat = '12/04 06:30:30 [VScript] [OHA side15 clock] 601.200 p=0 lane=3\n'
        data = 'noise\n' * 22000 + heartbeat + 'noise\n' * 21837
        got = self.read_clock(data)
        self.assertEqual(got['gameSeconds'], 601.2)
        self.assertTrue(got['due'])

    def test_pregame_is_not_elapsed_gameplay(self):
        got = self.read_clock('12/04 06:26:40 [VScript] [OHA side15 clock] -59.833 p=0 lane=3\n', True)
        self.assertEqual(got['gameSeconds'], -59.833)
        self.assertFalse(got['due'])
        self.assertIsNone(got['speedSample'])

    def test_old_clock_is_never_extrapolated(self):
        got = self.read_clock('12/04 06:30:30 [VScript] [OHA side15 clock] 590.000 p=0 lane=3\n'
                              + 'noise\n' * 100000)
        self.assertEqual(got['gameSeconds'], 590)
        self.assertFalse(got['due'])

    def test_stalled_heartbeat_is_an_abort_signal_before_target(self):
        old = (datetime.now() - timedelta(seconds=61)).strftime('%m/%d %H:%M:%S')
        got = self.read_clock(old + ' [VScript] [OHA side15 clock] 500.000 p=0 lane=3\n')
        self.assertEqual(got['gameSeconds'], 500)
        self.assertFalse(got['due'])
        self.assertEqual(got['clockStatus'], 'stale')

    def test_fresh_heartbeat_does_not_abort(self):
        now = datetime.now().strftime('%m/%d %H:%M:%S')
        got = self.read_clock(now + ' [VScript] [OHA side15 clock] 500.000 p=0 lane=3\n')
        self.assertFalse(got['due'])
        self.assertFalse(got['stale'])
        self.assertEqual(got['clockStatus'], 'ready')


if __name__ == '__main__':
    unittest.main()
