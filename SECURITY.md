# Security Policy

## Reporting a vulnerability

**Do not file security issues as public GitHub issues.**

Use one of:

1. **GitHub Security Advisory** — go to the [Security tab](https://github.com/tokelang/claude-code-skill/security) of this repo and click "Report a vulnerability." Private disclosure flow built into GitHub.
2. **Email** — security@tokelang.com.

Either channel reaches the maintainers privately.

## What we consider in-scope

- Hook scripts that mishandle user input or shell-inject
- The meter or telemetry reading or sending anything beyond what the README describes
- Privilege escalation via the plugin install path
- Any way for a malicious context file to compromise Claude Code's host environment
- The router guard failing open in a way that lets a worker run on a model the user did not allow

## Out of scope (please don't report)

- Meter cost figures that differ from your invoice (list prices, not your contract; report as a normal bug)
- "I don't like the output style" — that's `/tokelang-output off`, not a vulnerability
- Issues in dependencies that don't have a clear exploit path through this skill

## Response timeline

| Phase | Target |
|---|---|
| Acknowledge receipt | 72 hours |
| Initial triage | 7 days |
| Fix in flight | 30 days for critical / 90 days for high / 180 days for medium |
| Public disclosure | After fix ships + we coordinate timing with you |

## Disclosure credit

If you report a valid issue, we'll credit you in the security advisory and release notes (or keep you anonymous if you prefer).

## Supported versions

Only the latest v1.x.y minor release receives security fixes. Older minor versions are not back-patched.

## Bounty

No paid bounty program at this point. We may add one once revenue + headcount allow.
