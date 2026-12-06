/**
 * Lock a sub-plan's tests so implementers cannot change them unnoticed. Only the orchestrator runs lock, allow, fingerprint.
 *   node testlock.ts lock        <plan> <SP-NN> <file|dir>...  record sha256 of files (dirs expand to tracked files); paths from code repo root
 *   node testlock.ts verify      <plan> <SP-NN|all>            fail if a locked file changed or is gone, or the lock file is missing
 *   node testlock.ts guard       <plan> <SP-NN> <red_sha>      fail unless red_sha is an ancestor of HEAD and every later commit
 *                                                              touching a locked file is listed in <SP-NN>.arbiter
 *   node testlock.ts allow       <plan> <SP-NN> <sha>          record an arbiter commit as authorized
 *   node testlock.ts fingerprint <plan> <SP-NN>                one hash over the lock file, allow list, gate.ts and this script
 * Run from the code repo root. Locks live in <plan>/tests/locks/.
 */
import { createHash } from 'node:crypto';
import { spawnSync } from 'node:child_process';
import { appendFileSync, existsSync, mkdirSync, readdirSync, readFileSync, statSync, writeFileSync } from 'node:fs';
import { basename, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const USAGE = readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').slice(1, 9).map((l) => l.replace(/^ \* ?/, '')).join('\n');
const sha256 = (data: Buffer | string): string => createHash('sha256').update(data).digest('hex');
const note = (m: string): void => {
  console.error(m);
};

/** Thrown to end the run with a message and an exit code. */
class Stop extends Error {
  readonly code: number;
  constructor(message: string, code: number) {
    super(message);
    this.code = code;
  }
}

function git(args: readonly string[]): { ok: boolean; out: string } {
  const r = spawnSync('git', args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] });
  return { ok: r.status === 0, out: r.stdout };
}
const lines = (text: string): string[] => text.split('\n').filter((l) => l !== '');

/** `<sha256>  <path>` lines of a lock file, as sha256sum writes them. */
function entries(lockFile: string): { hash: string; path: string }[] {
  return lines(readFileSync(lockFile, 'utf8')).map((l) => {
    const m = /^(\S+) [ *](.*)$/.exec(l);
    return { hash: m?.[1] ?? '', path: m?.[2] ?? '' };
  });
}

function lockFiles(dir: string, sp: string): string[] {
  if (sp === 'all') {
    const found = existsSync(dir) ? readdirSync(dir).filter((f) => f.endsWith('.sha256')).sort().map((f) => join(dir, f)) : [];
    if (found.length === 0) throw new Stop(`testlock: no lock files in ${dir}`, 1);
    return found;
  }
  const one = join(dir, `${sp}.sha256`);
  if (!existsSync(one) || statSync(one).size === 0) throw new Stop(`testlock: lock file missing for ${sp}`, 1);
  return [one];
}

/** True when every locked file still has its recorded hash; prints what changed. */
export function verify(plan: string, sp: string): boolean {
  let files: string[];
  try {
    files = lockFiles(join(plan, 'tests', 'locks'), sp);
  } catch (e) {
    if (!(e instanceof Stop)) throw e;
    note(e.message);
    return false;
  }
  let ok = true;
  for (const l of files) {
    const bad = entries(l).filter(({ hash, path }) => !existsSync(path) || sha256(readFileSync(path)) !== hash);
    if (bad.length > 0) {
      ok = false;
      note(`testlock: LOCKED TEST CHANGED in ${basename(l, '.sha256')}. Only the arbiter edits locked tests.`);
      for (const { path } of bad) note(`${path}: FAILED${existsSync(path) ? '' : ' open or read'}`);
    }
  }
  if (ok) console.log(`testlock: locked tests unchanged (${String(files.length)} lock file(s))`);
  return ok;
}

function lock(plan: string, sp: string, given: readonly string[]): void {
  if (given.length === 0) throw new Stop('testlock: no files given', 2);
  const files: string[] = [];
  for (const p of given) {
    if (existsSync(p) && statSync(p).isDirectory()) files.push(...lines(git(['ls-files', '--', p]).out));
    else if (existsSync(p) && statSync(p).isFile()) files.push(p);
    else throw new Stop(`testlock: missing ${p}`, 1);
  }
  if (files.length === 0) throw new Stop(`testlock: no tracked files under ${given.join(' ')}`, 1);
  const dir = join(plan, 'tests', 'locks');
  const locks = join(dir, `${sp}.sha256`);
  mkdirSync(dir, { recursive: true });
  const kept = existsSync(locks) ? entries(locks) : [];
  for (const f of files) {
    const at = kept.findIndex((e) => e.path === f);
    if (at >= 0) kept.splice(at, 1);
    kept.push({ hash: sha256(readFileSync(f)), path: f });
  }
  kept.sort((x, y) => (x.path < y.path ? -1 : x.path > y.path ? 1 : 0));
  writeFileSync(locks, kept.map((e) => `${e.hash}  ${e.path}\n`).join(''));
  console.log(`testlock: ${sp} has ${String(kept.length)} locked file(s)`);
}

function guard(plan: string, sp: string, red: string): number {
  const dir = join(plan, 'tests', 'locks');
  const [locks] = lockFiles(dir, sp);
  const allow = join(dir, `${sp}.arbiter`);
  if (!git(['merge-base', '--is-ancestor', red, 'HEAD']).ok)
    throw new Stop(`testlock: red_sha ${red} is not an ancestor of HEAD (rebased? relock)`, 1);
  const paths = entries(locks ?? '').map((e) => e.path);
  if (!git(['ls-files', '--error-unmatch', '--', ...paths]).ok) throw new Stop('testlock: locked path not tracked in this repo', 1);
  const allowed = existsSync(allow) ? lines(readFileSync(allow, 'utf8')) : [];
  let bad = false;
  for (const c of lines(git(['log', '--format=%H', `${red}..HEAD`, '--', ...paths]).out)) {
    if (allowed.includes(c)) continue;
    note(`testlock: commit ${git(['log', '-1', '--format=%h %s', c]).out.trim()} changes locked files and is not an authorized arbiter commit`);
    bad = true;
  }
  if (!bad) console.log(`testlock: no unauthorized changes since ${red}`);
  return bad ? 1 : 0;
}

function main(argv: readonly string[]): number {
  const [cmd = '', plan = '', sp = '', ...rest] = argv;
  if (cmd === '' || plan === '' || sp === '') throw new Stop(USAGE, 2);
  const dir = join(plan, 'tests', 'locks');
  switch (cmd) {
    case 'lock':
      lock(plan, sp, rest);
      return 0;
    case 'verify':
      return verify(plan, sp) ? 0 : 1;
    case 'guard':
      if (rest[0] === undefined || rest[0] === '') throw new Stop(USAGE, 2);
      return guard(plan, sp, rest[0]);
    case 'allow': {
      if (rest[0] === undefined || rest[0] === '') throw new Stop('testlock: sha required', 1);
      const r = git(['rev-parse', '--verify', `${rest[0]}^{commit}`]);
      if (!r.ok) return 1;
      mkdirSync(dir, { recursive: true });
      appendFileSync(join(dir, `${sp}.arbiter`), `${r.out.trim()}\n`);
      console.log(`testlock: authorized ${r.out.trim()} for ${sp}`);
      return 0;
    }
    case 'fingerprint': {
      lockFiles(dir, sp);
      const parts = [join(dir, `${sp}.sha256`), join(dir, `${sp}.arbiter`), join(plan, 'scripts', 'gate.ts'), join(plan, 'scripts', 'testlock.ts')];
      console.log(sha256(Buffer.concat(parts.filter((p) => existsSync(p)).map((p) => readFileSync(p)))));
      return 0;
    }
    default:
      throw new Stop(USAGE, 2);
  }
}

if (process.argv[1] !== undefined && fileURLToPath(import.meta.url) === process.argv[1]) {
  try {
    process.exitCode = main(process.argv.slice(2));
  } catch (e) {
    if (!(e instanceof Stop)) throw e;
    (e.code === 2 ? console.log : note)(e.message);
    process.exitCode = e.code;
  }
}
