"""Run through run.sh. Every test has its own config and data folder."""
import datetime, json, os, shutil, subprocess, sys, tempfile, time, unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, '..', 'wind-down')
HOOK = os.path.join(HERE, '..', 'refuse-agents')
ROOT = os.path.join(HERE, '..', '..', '..')
STATUSLINE = os.path.join(ROOT, 'statusline', 'statusline.js')
HOUR = 3600


def bash():
    """Git Bash on Windows, where a bare `bash` can be WSL's."""
    if os.name == 'nt':
        for folder in os.environ['PATH'].split(os.pathsep):
            path = os.path.join(folder, 'bash.exe')
            if 'system32' not in path.lower() and 'windowsapps' not in path.lower() and os.path.isfile(path):
                return path
    return 'bash'


class Case(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.mkdtemp()
        self.addCleanup(shutil.rmtree, self.tmp, True)
        self.config = os.path.join(self.tmp, 'config')
        self.kiln = os.path.join(self.tmp, 'kiln')
        self.state_file = os.path.join(self.config, 'state', 'wind-down', 'sess.json')
        self.transcript = os.path.join(self.config, 'projects', 'p', 'sess.jsonl')
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(('KILN_', 'CLAUDE'))}
        self.env.update(CLAUDE_CONFIG_DIR=self.config, CLAUDE_CODE_SESSION_ID='sess',
                        KILN_DATA_DIR=self.kiln, KILN_SESSION='k1', WIND_DOWN_POLL='0.1',
                        WIND_DOWN_REFRESH_WAIT='0.5', WIND_DOWN_GRACE_WAIT='0.5')

    def write(self, path, data):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path + '.new', 'w', encoding='utf-8') as f:
            f.write(data if isinstance(data, str) else json.dumps(data))
        for _ in range(50):
            try:
                return os.replace(path + '.new', path)
            except PermissionError:
                time.sleep(0.02)
        self.fail('could not write ' + path)

    def usage(self, five=None, week=None, age=0, reset=HOUR, name='k1', config=None, limits_file=False):
        limits = {k: {'used_percentage': v, 'resets_at': int(time.time() + reset)}
                  for k, v in (('five_hour', five), ('seven_day', week)) if v is not None}
        ts = datetime.datetime.fromtimestamp(time.time() - age, datetime.timezone.utc)
        transcript = os.path.join(config, 'projects', 'p', 'x.jsonl') if config else self.transcript
        folder = os.path.join(self.config, 'state', 'statusline') if limits_file \
            else os.path.join(self.kiln, 'statusline')
        self.write(os.path.join(folder, name + '.json'),
                   {'ts': ts.strftime('%Y-%m-%dT%H:%M:%S.000Z'),
                    'payload': {'transcript_path': transcript, 'rate_limits': limits}})

    def agent(self):
        self.write(os.path.join(self.transcript[:-6], 'subagents', 'agent-1.jsonl'), '{}')

    def popen(self, *args):
        p = subprocess.Popen([sys.executable, SCRIPT, *args], env=self.env, text=True,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.addCleanup(lambda: (p.poll() is None and p.kill(), p.communicate()))
        return p

    def run_(self, *args):
        p = self.popen(*args)
        out, err = p.communicate(timeout=20)
        self.assertEqual(err, '')
        return p.returncode, out.strip()

    def state(self):
        with open(self.state_file, encoding='utf-8') as f:
            return json.load(f)

    def patch(self, **changes):
        self.write(self.state_file, {**self.state(), **changes})

    def begin(self, *args):
        code, out = self.run_('start', *args)
        self.assertEqual(code, 0, out)
        return self.state()['id']

    def runs_on(self, p):
        time.sleep(0.8)
        self.assertIsNone(p.poll(), 'ended early')

    def ends(self, p, line, code=0):
        out, err = p.communicate(timeout=20)
        self.assertEqual((out.strip(), err, p.returncode), (line, '', code))


class Command(Case):
    def test_windows(self):
        self.usage(40, 50)
        code, out = self.run_('start', '65')
        self.assertRegex(out, r'^watching \w+: 5-hour usage 40%, stop point 65%, resets in 0h 59m$')
        self.assertEqual((self.state()['window'], self.state()['stop']), ('five_hour', 65))
        self.assertIn('weekly usage 50%, stop point 80%', self.run_('start', '80', 'weekly')[1])
        self.assertEqual((self.state()['window'], self.state()['stop']), ('seven_day', 80))

    def test_bad_input(self):
        self.usage(40, 50)
        for args in ([], ['0'], ['96'], ['100'], ['6.5'], ['-5'], ['abc'], ['65', 'monthly'], ['65', 'weekly', 'x']):
            code, out = self.run_('start', *args)
            self.assertEqual(code, 2, args)
            self.assertIn('usage: ', out)
            self.assertFalse(os.path.exists(self.state_file), args)

    def test_bad_input_keeps_the_watch(self):
        self.usage(40)
        first = self.begin('65')
        self.run_('start', 'abc')
        self.assertEqual(self.state()['id'], first)

    def test_off(self):
        self.usage(40)
        p = self.popen('watch', self.begin('65'))
        self.runs_on(p)
        self.assertEqual(self.run_('start', 'off'), (0, 'off'))
        self.ends(p, 'off')
        self.assertEqual(self.run_('off'), (0, 'nothing to end'))

    def test_replaced(self):
        self.usage(40)
        p = self.popen('watch', self.begin('65'))
        self.runs_on(p)
        second = self.begin('80')
        self.ends(p, 'replaced')
        self.assertEqual((self.state()['id'], self.state()['state']), (second, 'watching'))

    def test_new_number_refused_while_closing(self):
        self.usage(70)
        self.begin('65')
        before = self.state()
        self.assertEqual(self.run_('start', '80')[0], 2)
        self.assertEqual(self.state(), before)

    def test_no_usage(self):
        self.assertEqual(self.run_('start', '65'), (3, 'unknown'))
        self.write(os.path.join(self.kiln, 'statusline', 'k1.json'), '{broken')
        self.assertEqual(self.run_('start', '65'), (3, 'unknown'))
        self.usage()
        self.assertEqual(self.run_('start', '65'), (3, 'unknown'))
        self.assertFalse(os.path.exists(self.state_file))

    def test_watch_never_creates_a_state(self):
        self.usage(40)
        self.assertEqual(self.run_('watch', 'abcd'), (0, 'off'))
        self.assertFalse(os.path.exists(self.state_file))


class Watch(Case):
    def test_stops_at_the_point(self):
        self.usage(64)
        p = self.popen('watch', self.begin('65'))
        self.runs_on(p)
        self.usage(65)
        self.ends(p, 'stop 65')
        self.assertEqual(self.state()['state'], 'closing')

    def test_already_past(self):
        self.usage(70)
        self.assertRegex(self.run_('start', '65')[1], r'^id \w+\s+stop 70$')
        self.assertEqual(self.state()['state'], 'closing')

    def test_highest_of_the_same_account(self):
        self.usage(14)
        self.usage(32, name='k2')
        self.usage(90, name='k3', config=os.path.join(self.tmp, 'other'))
        self.usage(80, name='k4', age=700)
        self.assertIn('usage 32%', self.run_('start', '65')[1])

    def test_old_window_of_another_session(self):
        self.usage(5, reset=5 * HOUR)
        self.usage(90, name='k2', reset=HOUR)
        self.assertIn('usage 5%', self.run_('start', '65')[1])

    def test_without_kiln(self):
        self.usage(20)
        self.usage(33, name='limits-sess', limits_file=True)
        self.assertIn('usage 20%', self.run_('start', '65')[1])
        del self.env['KILN_DATA_DIR']
        self.assertIn('usage 33%', self.run_('start', '65')[1])

    def test_stale_with_agents(self):
        self.agent()
        for used, age, stale in ((55, 310, True), (55, 280, False), (40, 910, True), (40, 880, False)):
            with self.subTest(used=used, age=age):
                self.usage(used, age=age)
                p = self.popen('watch', self.begin('65'))
                if stale:
                    self.ends(p, 'stale')
                else:
                    self.runs_on(p)

    def test_never_stale_without_agents(self):
        self.usage(55, age=2000)
        self.runs_on(self.popen('watch', self.begin('65')))

    def test_refresh(self):
        self.agent()
        self.usage(55, age=400)
        watch = self.begin('65')
        self.assertEqual(self.run_('watch', watch), (0, 'stale'))
        self.assertEqual(self.run_('watch', watch), (0, 'stale'))
        self.assertEqual(self.run_('watch', watch), (3, 'unknown'))
        self.usage(56)
        p = self.popen('watch', watch)
        self.runs_on(p)
        self.assertEqual(self.state()['beats'], 0)

    def test_window_resets(self):
        self.usage(40)
        p = self.popen('watch', self.begin('65'))
        self.usage(90, reset=-10)
        self.runs_on(p)
        self.usage()
        self.runs_on(p)
        self.usage(66, reset=5 * HOUR)
        self.ends(p, 'stop 66')


class Grace(Case):
    def closing(self, stop, used):
        self.usage(used)
        self.begin(str(stop))
        return self.state()['id']

    def test_usage_cutoff(self):
        watch = self.closing(65, 66)
        self.assertEqual(self.run_('grace', watch), (0, 'refresh'))
        self.usage(70)
        self.assertEqual(self.run_('grace', watch), (0, 'cutoff: usage is at 70%'))

    def test_high_stop_point(self):
        watch = self.closing(95, 96)
        self.assertEqual(self.run_('grace', watch), (0, 'refresh'))
        self.usage(97)
        self.assertEqual(self.run_('grace', watch), (0, 'cutoff: usage is at 97%'))

    def test_time_cutoff_without_a_number(self):
        watch = self.closing(65, 66)
        os.remove(os.path.join(self.kiln, 'statusline', 'k1.json'))
        self.assertEqual(self.run_('grace', watch), (0, 'refresh'))
        self.patch(started=time.time() - 600)
        self.assertEqual(self.run_('grace', watch), (0, 'cutoff: 10 minutes are up'))


class Hook(Case):
    def hook(self, text):
        p = subprocess.run([bash(), HOOK], input=text, env=self.env, text=True, capture_output=True, timeout=20)
        self.assertEqual((p.returncode, p.stderr), (0, ''))
        return p.stdout

    def test_refuses_only_while_closing(self):
        call = json.dumps({'session_id': 'sess', 'agent_id': 'a1', 'tool_name': 'Agent'})
        self.assertEqual(self.hook(call), '')
        self.usage(40)
        self.begin('65')
        self.assertEqual(self.hook(call), '')
        self.usage(70)
        self.begin('65')
        out = json.loads(self.hook(call))['hookSpecificOutput']
        self.assertEqual((out['hookEventName'], out['permissionDecision']), ('PreToolUse', 'deny'))
        self.assertIn('Winding down at 65% usage', out['permissionDecisionReason'])
        self.assertEqual(self.hook('{"session_id": "other"}'), '')
        self.run_('off')
        self.assertEqual(self.hook(call), '')

    def test_errors_let_the_call_through(self):
        for text in ('', 'not json', '{"session_id": "../sess"}'):
            self.assertEqual(self.hook(text), '')
        self.write(self.state_file, '{"state": "clos')
        self.assertEqual(self.hook('{"session_id":"sess"}'), '')


@unittest.skipUnless(shutil.which('node'), 'no node')
class StatusLine(Case):
    @classmethod
    def setUpClass(cls):
        # The first start of node on a fresh CI machine can take longer than a test may.
        began = time.time()
        subprocess.run(['node', '--version'], check=True, capture_output=True, timeout=120)
        print(f'first node start: {time.time() - began:.1f}s')

    def line(self):
        data = {'session_id': 'sess', 'transcript_path': self.transcript, 'model': {'id': 'opus'},
                'rate_limits': {'five_hour': {'used_percentage': 42, 'resets_at': int(time.time() + HOUR)}}}
        p = subprocess.run(['node', STATUSLINE], input=json.dumps(data), env=self.env, text=True,
                           capture_output=True, timeout=20)
        self.assertEqual((p.returncode, p.stderr), (0, ''))
        return p.stdout

    def test_saves_what_the_watch_reads(self):
        del self.env['KILN_DATA_DIR']
        self.assertIn('opus', self.line())
        self.assertIn('usage 42%', self.run_('start', '65')[1])

    def test_unwritable_folder_keeps_the_line(self):
        good = self.line()
        shutil.rmtree(os.path.join(self.config, 'state'))
        self.write(os.path.join(self.config, 'state'), 'a file, not a folder')
        self.assertEqual(self.line(), good)


class Skill(unittest.TestCase):
    def test_only_the_user_starts_it(self):
        with open(os.path.join(HERE, '..', '..', 'SKILL.md'), encoding='utf-8') as f:
            self.assertIn('\ndisable-model-invocation: true\n', f.read().split('\n---\n')[0] + '\n')


if __name__ == '__main__':
    unittest.main()
