/**
 * <plan>/scripts/gate-conf.ts: the only plan-specific part of the gate. gate.ts loads it.
 * Write it from the project notes' Gate section. If the project keeps shared profiles,
 * import them here and add only the per-sub-plan checks. Keep the exports below; gate.ts relies on them.
 */
import { spawnSync } from 'node:child_process';
import { existsSync } from 'node:fs';

/** Thrown by a check to fail the gate with a message. */
export class GateFail extends Error {}
export function fail(message: string): never {
  throw new GateFail(message);
}

/** One repo kind. Every member but `globs` is optional. */
export interface Profile {
  /** Run the repo's tests, writing JUnit XML files into `reportDir`, all output on `log` (a file descriptor). The exit status is ignored. */
  tests?: (reportDir: string, log: number) => void;
  /** Build, typecheck and lint; false fails the gate. */
  build?: () => boolean;
  /** Mutation check on changed code; false fails the gate. */
  mutation?: () => boolean;
  /** Docs checks on the changed files, or the batch row's files; false fails the gate. */
  docs?: (files: readonly string[]) => boolean;
  /** Banned markers in lines added since base_sha. */
  markers?: RegExp;
  /** Pathspecs the markers are searched in. */
  globs: readonly string[];
}

/** A failure counts as an assertion when its type or message matches this. */
export const ASSERTION_RE = /AssertionError|AssertionFailedError|ComparisonFailure/;

const run = (cmd: string, args: readonly string[], stdio: ['inherit', 'inherit' | 'ignore' | number, 'inherit' | number]): boolean =>
  spawnSync(cmd, [...args], { stdio }).status === 0;

const tsProfile: Profile = {
  tests(reportDir, log) {
    if (!existsSync('node_modules')) run('npm', ['ci', '--no-audit', '--no-fund'], ['inherit', 'ignore', log]);
    run('npm', ['test', '--', '--reporter=default', '--reporter=junit', `--outputFile.junit=${reportDir}/report.xml`], ['inherit', log, log]);
  },
  build: () => run('npm', ['run', 'typecheck'], ['inherit', 'ignore', 'inherit']),
  markers: /\.(skip|only|todo)\b|eslint-disable|@ts-/,
  globs: ['*.ts'],
};
// Gradle: tests run './gradlew test --continue', then copy build/test-results/**/TEST-*.xml into reportDir.

const docsProfile: Profile = {
  docs: (files) => run('vale', ['--minAlertLevel=error', ...files], ['inherit', 'inherit', 'inherit']),
  globs: ['.'],
};

/** Required: map each sub-plan `repo:` (lowercased) to a profile; undefined fails the gate. */
export function profileOf(repo: string): Profile | undefined {
  if (repo === 'api' || repo === 'web') return tsProfile;
  return repo === 'docs' ? docsProfile : undefined;
}

/** What a check can use. `batchFiles` is the batch row's files, empty without a row. */
export interface CheckContext {
  plan: string;
  sp: string;
  repo: string;
  kind: string;
  base: string;
  row: string;
  batchFiles: readonly string[];
}

/** Extra green check for one sub-plan (key = sub-plan id), run after its kind's steps; throw with fail(). */
export const checks: Readonly<Record<string, (ctx: CheckContext) => void>> = {
  'SP-04': () => {
    if (spawnSync('grep', ['-q', 'owner steps', 'STATUS.md']).status !== 0) fail('STATUS.md lacks the owner steps');
  },
};
