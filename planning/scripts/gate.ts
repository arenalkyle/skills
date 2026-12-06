/**
 * Plan gate engine. Copy into <plan>/scripts/ beside gate-conf.ts; never edit per plan.
 *   node gate.ts SP-NN red|green [row]     run from the checkout root of the sub-plan's repo
 * Plan-specific commands live in <plan>/scripts/gate-conf.ts.
 */
import { spawnSync } from 'node:child_process';
import { closeSync, existsSync, mkdirSync, openSync, readdirSync, readFileSync, rmSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';
import type * as Conf from './gate-conf.ts';
import { verify } from './testlock.ts';

type Profile = Conf.Profile;
// gate-conf.ts is the plan's own file, loaded at run time so a missing one fails with a message.
let conf: typeof Conf;
const fail = (message: string): never => conf.fail(message);

const USAGE = 'usage: gate.ts SP-NN red|green [batch row]';
type State = 'passed' | 'assertion' | 'error' | 'skipped';

const lines = (text: string): string[] => text.split('\n').filter((l) => l !== '');
const git = (args: readonly string[]): { ok: boolean; out: string } => {
  const r = spawnSync('git', [...args], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'] });
  return { ok: r.status === 0, out: r.stdout };
};
const decode = (s: string): string =>
  s.replace(/&(lt|gt|quot|apos|amp);/g, (_m, e: string) => ({ lt: '<', gt: '>', quot: '"', apos: "'", amp: '&' })[e] ?? '');

interface Case {
  name: string;
  classname: string;
  state: State;
}

/** Test cases of every JUnit XML file in `dir` (file-name order), with the states the old Python reader gave. */
function junitCases(dir: string): Case[] {
  const out: Case[] = [];
  for (const f of readdirSync(dir).filter((x) => x.endsWith('.xml')).sort()) {
    const xml = readFileSync(join(dir, f), 'utf8').replace(/<!\[CDATA\[[\s\S]*?\]\]>/g, '').replace(/<system-(out|err)\b[\s\S]*?<\/system-\1>/g, '');
    for (const m of xml.matchAll(/<testcase\b([^>]*?)(?:\/>|>([\s\S]*?)<\/testcase>)/g)) {
      const attr = (src: string, k: string): string => decode(new RegExp(`\\b${k}="([^"]*)"`).exec(src)?.[1] ?? '');
      const body = m[2] ?? '';
      const tag = (t: string): string | undefined => new RegExp(`<${t}\\b([^>]*?)/?>`).exec(body)?.[1];
      const [failure, error] = [tag('failure'), tag('error')];
      const bad = failure ?? error;
      let state: State = 'passed';
      if (tag('skipped') !== undefined) state = 'skipped';
      else if (bad !== undefined)
        state = failure !== undefined && conf.ASSERTION_RE.test(`${attr(bad, 'type')} ${attr(bad, 'message')}`) ? 'assertion' : 'error';
      out.push({ name: attr(m[1] ?? '', 'name'), classname: attr(m[1] ?? '', 'classname'), state });
    }
  }
  return out;
}

const isGateFail = (e: unknown): boolean => e instanceof conf.GateFail;

function gate(sp: string, mode: string, row: string): void {
  const plan = dirname(dirname(fileURLToPath(import.meta.url)));
  const subDir = join(plan, 'sub-plans');
  const found = readdirSync(subDir).filter((f) => f.startsWith(`${sp}-`) && f.endsWith('.md')).sort()[0];
  if (found === undefined) {
    console.error(`gate: no sub-plan ${sp}`);
    process.exitCode = 2;
    return;
  }
  const file = join(subDir, found);
  const front = (key: string): string => {
    let n = 0;
    for (const l of readFileSync(file, 'utf8').split('\n')) {
      if (l === '---') n += 1;
      else if (n === 1 && l.trim().split(/\s+/)[0] === `${key}:`) return l.replace(/^[^:]+:[ ]*/, '').replace(/[ ]*#.*$/, '');
    }
    return '';
  };
  const [repo, kind, base] = [front('repo').toLowerCase(), front('kind'), front('base_sha')];
  const label = `${sp}${row === '' ? '' : ` row ${row}`} ${mode}`;
  const reportDir = join(process.env['TMPDIR'] ?? '/tmp', `gate-${basename(plan)}`, `${sp}${row === '' ? '' : `-r${row}`}-${mode}`);
  rmSync(reportDir, { recursive: true, force: true });
  mkdirSync(reportDir, { recursive: true });
  const p: Profile | undefined = conf.profileOf(repo);
  if (p === undefined) fail(`gate-conf.ts has no profile for repo ${repo}`);

  // Batch row files: the Files cell of row `row` in the sub-plan's "## Batch" table, backticked paths.
  let batchFiles: string[] = [];
  if (row !== '') {
    let inBatch = false;
    const cells: string[] = [];
    for (const l of readFileSync(file, 'utf8').split('\n')) {
      if (l.startsWith('## ')) inBatch = l === '## Batch';
      const f = l.split('|');
      if (inBatch && f.length > 3 && (f[1] ?? '').trim() === row) cells.push(f[2] ?? '');
    }
    if (cells.join('\n').replace(/\n+$/, '') === '') fail(`no row ${row} in ## Batch`);
    batchFiles = (cells.join('\n').match(/`[^`]+`/g) ?? []).map((c) => c.replaceAll('`', ''));
  }

  // TEST-PLAN rows for this sub-plan with Verify = test: [name, red].
  const tests = (): [string, string][] => {
    const rows: [string, string][] = [];
    for (const l of readFileSync(join(plan, 'tests', 'TEST-PLAN.md'), 'utf8').split('\n')) {
      const f = l.split('|').map((x) => x.trim());
      if (f.length > 5 && f[5] === sp && f[2] === 'test') rows.push([(f[3] ?? '').replaceAll('`', ''), (f[4] ?? '').replaceAll('`', '')]);
    }
    return rows;
  };

  const runTests = (): void => {
    if (p.tests === undefined) fail('gate-conf.ts defines no tests for this profile');
    const log = openSync(`${reportDir}.log`, 'w');
    try {
      p.tests(reportDir, log);
    } finally {
      closeSync(log);
    }
    if (!readdirSync(reportDir).some((f) => f.endsWith('.xml'))) fail(`no JUnit XML in ${reportDir}; see ${reportDir}.log`);
  };
  const result = (name: string): State | 'missing' => {
    const hit = junitCases(reportDir).find(
      (c) => [c.name, `${c.classname}.${c.name}`, `${c.classname} > ${c.name}`, `${c.classname}#${c.name}`].includes(name) || c.name.endsWith(` > ${name}`),
    );
    return hit?.state ?? 'missing';
  };
  const checkNames = (want: 'red' | 'green'): void => {
    const rows = tests();
    for (const [name, red] of rows) {
      const r = result(name);
      if (want === 'green') {
        if (r !== 'passed') fail(`test '${name}' is ${r}`);
      } else if (red === 'passes') {
        if (r !== 'passed') fail(`Red: passes test '${name}' is ${r}`);
      } else if (r !== 'assertion') fail(`test '${name}' must fail on an assertion, got ${r}`);
    }
    if (rows.length === 0) fail(`no TEST-PLAN test rows for ${sp}`);
  };
  const changedFiles = (): string[] => {
    const tracked = lines(git(['diff', '--name-only', '--diff-filter=AM', base, '--']).out);
    return [...new Set([...tracked, ...lines(git(['ls-files', '-o', '--exclude-standard', '--']).out)])].sort();
  };
  const noNewMarkers = (): void => {
    if (base === '') fail(`base_sha is empty in ${file}`);
    if (p.markers !== undefined) {
      const globs = p.globs;
      let added = lines(git(['diff', base, '--', ...globs]).out).filter((l) => l.startsWith('+') && !l.startsWith('+++')).join('\n');
      for (const u of lines(git(['ls-files', '-o', '--exclude-standard', '--', ...globs]).out)) added += `\n${readFileSync(u, 'utf8')}`;
      if (p.markers.test(added)) fail(`new skip, only or suppression marker since ${base}`);
    }
    if (git(['grep', '-n', '--untracked', '-F', `STUB(${sp})`, '--', '.']).ok) fail(`STUB(${sp}) marker left`);
  };
  const lockVerify = (): void => {
    if (!verify(plan, sp)) fail('locked test files changed');
  };
  const buildOrFail = (name: string, step: (() => boolean) | undefined): void => {
    if (step !== undefined && !step()) fail(`${name} failed`);
  };
  const pass = (): void => {
    console.log(`GATE PASS ${label}`);
  };

  try {
    if (mode === 'red') {
      if (kind !== 'code') console.log(`gate: ${sp} is ${kind}; no red step`);
      else {
        runTests();
        checkNames('red');
      }
      pass();
      return;
    }
    switch (kind) {
      case 'code':
        lockVerify();
        buildOrFail('build', p.build);
        runTests();
        if (junitCases(reportDir).some((c) => c.state === 'assertion' || c.state === 'error')) fail(`a test failed; see ${reportDir}.log`);
        checkNames('green');
        noNewMarkers();
        buildOrFail('mutation', p.mutation);
        break;
      case 'config':
        if (existsSync(join(plan, 'tests', 'locks', `${sp}.sha256`)) && statSync(join(plan, 'tests', 'locks', `${sp}.sha256`)).size > 0) lockVerify();
        buildOrFail('build', p.build);
        if (tests().length > 0) {
          runTests();
          checkNames('green');
        }
        break;
      case 'docs':
        if (p.docs !== undefined) {
          let files = batchFiles;
          if (row === '') {
            if (base === '') fail(`base_sha is empty in ${file}`);
            files = changedFiles();
          }
          if (files.length > 0 && !p.docs(files)) fail('docs check failed');
        }
        break;
      default:
        fail(`unknown kind ${kind}`);
    }
    const extra = conf.checks[sp];
    if (extra !== undefined) extra({ plan, sp, repo, kind, base, row, batchFiles });
    pass();
  } catch (e) {
    if (!isGateFail(e)) throw e;
    console.error(`GATE FAIL ${label}: ${e.message}`);
    process.exitCode = 1;
  }
}

async function main(): Promise<void> {
  const [sp, mode, row = ''] = process.argv.slice(2);
  if (sp === undefined || mode === undefined) {
    console.error(USAGE);
    process.exitCode = 1;
    return;
  }
  if (mode !== 'red' && mode !== 'green') {
    console.error(USAGE);
    process.exitCode = 2;
    return;
  }
  const confFile = join(dirname(fileURLToPath(import.meta.url)), 'gate-conf.ts');
  if (!existsSync(confFile)) {
    console.error(`GATE FAIL ${sp}${row === '' ? '' : ` row ${row}`} ${mode}: missing ${confFile}`);
    process.exitCode = 1;
    return;
  }
  conf = (await import(pathToFileURL(confFile).href)) as typeof Conf;
  try {
    gate(sp, mode, row);
  } catch (e) {
    if (!isGateFail(e)) throw e;
    console.error(`GATE FAIL ${sp}${row === '' ? '' : ` row ${row}`} ${mode}: ${(e as Error).message}`);
    process.exitCode = 1;
  }
}

await main();
