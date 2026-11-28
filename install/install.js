#!/usr/bin/env node
/*
 * Tokelang Claude Code plugin — NPX installer (fallback path).
 *
 *   npx @tokelang-lite/claude-code-skill
 *
 * The preferred install is Claude Code's own plugin system:
 *   claude plugin marketplace add tokelang/claude-code-skill
 *   claude plugin install tokelang@tokelang
 *
 * This installer is for people who would rather not add a marketplace. It copies the plugin
 * (skills, agents, hooks) to `~/.claude/skills/tokelang/`, where Claude Code loads it as a personal
 * skills-directory plugin (`tokelang@skills-dir`). Everything it installs is a readable shell
 * script or Markdown file from this package; nothing is downloaded and there is no binary.
 *
 * Env: TOKELANG_INSTALL_DIR  install somewhere else (default: $CLAUDE_CONFIG_DIR or ~/.claude → /skills/tokelang)
 * Flags: --dry-run (report, change nothing), --force (reinstall the same version), --help.
 */

'use strict';

const fs = require('fs');
const os = require('os');
const path = require('path');

const PKG_ROOT = path.resolve(__dirname, '..');
const PKG = require(path.join(PKG_ROOT, 'package.json'));
const ARGS = process.argv.slice(2);
const DRY_RUN = ARGS.includes('--dry-run');
const FORCE = ARGS.includes('--force');

if (ARGS.includes('--help') || ARGS.includes('-h')) {
  console.log(
    [
      'Tokelang Claude Code plugin installer',
      '',
      'Usage: npx @tokelang-lite/claude-code-skill [--dry-run] [--force]',
      '',
      '  --dry-run   Show what would happen; change nothing.',
      '  --force     Reinstall even if this version is already installed.',
      '',
      'Installs to ~/.claude/skills/tokelang/ (override with TOKELANG_INSTALL_DIR).',
      'Preferred instead: claude plugin marketplace add tokelang/claude-code-skill',
    ].join('\n'),
  );
  process.exit(0);
}

const PLUGIN_PARTS = ['.claude-plugin/plugin.json', 'skills', 'agents', 'hooks', 'docs', 'README.md', 'LICENSE'];

// Files the 1.0.x plugin left in ~/.claude. They only fed the removed savings counter.
const LEGACY_FILES = ['.tokelang-lifetime.json', '.tokelang-statusline-suffix'];
const LEGACY_PREFIX = '.tokelang-session-';

function fail(msg) {
  console.error(`\n✗ ${msg}`);
  process.exit(1);
}

function copyTree(src, dest) {
  if (fs.statSync(src).isDirectory()) {
    fs.mkdirSync(dest, { recursive: true });
    for (const entry of fs.readdirSync(src)) copyTree(path.join(src, entry), path.join(dest, entry));
    return;
  }
  fs.mkdirSync(path.dirname(dest), { recursive: true });
  fs.copyFileSync(src, dest);
  if (src.endsWith('.sh')) fs.chmodSync(dest, 0o755);
}

function installedVersion(dir) {
  try {
    return JSON.parse(fs.readFileSync(path.join(dir, '.claude-plugin', 'plugin.json'), 'utf8')).version;
  } catch {
    return null;
  }
}

function main() {
  const configDir = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), '.claude');
  const installDir = process.env.TOKELANG_INSTALL_DIR || path.join(configDir, 'skills', 'tokelang');
  const current = installedVersion(installDir);

  console.log(`Tokelang Claude Code plugin v${PKG.version}`);
  console.log(`  install : ${installDir}`);
  if (current) console.log(`  found   : v${current}`);

  if (current === PKG.version && !FORCE) {
    console.log('\n• This version is already installed. Re-run with --force to reinstall.');
    return;
  }
  if (DRY_RUN) {
    console.log(`\n[dry-run] would ${current ? 'replace' : 'create'} ${installDir} with: ${PLUGIN_PARTS.join(', ')}`);
    return;
  }

  // Fresh assemble: the directory is ours, so clear it. This also removes the 1.0.x engine binary,
  // statusline and compression hooks when upgrading.
  fs.rmSync(installDir, { recursive: true, force: true });
  for (const part of PLUGIN_PARTS) {
    const src = path.join(PKG_ROOT, part);
    if (!fs.existsSync(src)) fail(`package is missing ${part}`);
    copyTree(src, path.join(installDir, part));
  }

  let removed = 0;
  for (const name of fs.existsSync(configDir) ? fs.readdirSync(configDir) : []) {
    if (LEGACY_FILES.includes(name) || name.startsWith(LEGACY_PREFIX)) {
      fs.rmSync(path.join(configDir, name), { force: true });
      removed += 1;
    }
  }

  console.log(`\n✓ Installed tokelang@skills-dir v${PKG.version} → ${installDir}`);
  if (removed) console.log(`  removed ${removed} leftover file(s) from v1.0.x`);
  console.log('\nNext:');
  console.log('  • Restart Claude Code (or run /reload-plugins).');
  console.log('  • Try /tokelang-stats to see where your session tokens go.');
  console.log('  • Requires jq on your PATH (https://jqlang.org).');
  console.log('  • Uninstall: rm -rf ' + installDir);
  console.log('\nInstall it one way only: if you also add the marketplace version, remove this folder.');
}

main();
