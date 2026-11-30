// Bundle budget: the JavaScript and CSS the browser downloads for the first page, gzipped. Raise the budget in a
// reviewed change, with the reason; don't raise it to get green. Also: no inline code in the built page (the CSP).
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { gzipSync } from 'node:zlib';

const budgetKb = 150;
const dir = 'dist/assets';
const files = readdirSync(dir).filter((name) => /\.(js|css)$/.test(name));
const bytes = files.reduce((sum, name) => sum + gzipSync(readFileSync(join(dir, name))).length, 0);
const kb = bytes / 1024;
console.log(
  `bundle: ${kb.toFixed(1)} kB gzipped in ${String(files.length)} files (budget ${String(budgetKb)} kB)`,
);
if (files.length === 0 || kb > budgetKb) {
  console.error(files.length === 0 ? 'bundle: nothing was built' : 'bundle: over budget');
  process.exit(1);
}

// The Content-Security-Policy (security-headers.conf) allows scripts and styles from this origin only, so an inline
// <script>, <style> or style="" in the built page would be blocked in the browser. Fail the build instead.
const html = readFileSync('dist/index.html', 'utf8');
const inline = [
  ...html.matchAll(/<script\b(?![^>]*\bsrc=)[^>]*>/gi),
  ...html.matchAll(/<style\b[^>]*>/gi),
  ...html.matchAll(/\sstyle=/gi),
  ...html.matchAll(/\son[a-z]+=/gi),
].map((match) => match[0].trim());
if (inline.length > 0) {
  console.error(`bundle: dist/index.html has inline code the CSP blocks: ${inline.join(', ')}`);
  process.exit(1);
}
