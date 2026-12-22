# zai-deploy

Agent-first command-line tool for the GLM Coding Plan: query plan usage, submit case
feedback, deploy projects of any language to the GLM Coding Plan deploy service, inspect
and apply database migrations, and print versioned agent guides.

Every command writes exactly one JSON object to stdout and returns a documented exit
code, so AI agents and scripts can call it without parsing free text.

## Installation

macOS (Apple Silicon or Intel) and Linux (arm64 or x64, glibc):

```bash
curl -fsSL https://raw.githubusercontent.com/yuanmingyi/zai-deploy/main/install.sh | sh
zai-deploy --version
```

The script downloads the archive for your platform from
[GitHub Releases](https://github.com/yuanmingyi/zai-deploy/releases), checks it against
`SHA256SUMS` and installs the single `zai-deploy` executable into `~/.local/bin`. No
Node.js is needed. Options (environment variables):

| Variable | Meaning |
| --- | --- |
| `ZAI_DEPLOY_VERSION` | Release tag to install, e.g. `v0.2.0`. Default: the latest release. |
| `ZAI_DEPLOY_INSTALL_DIR` | Install directory. Default: `~/.local/bin`. |

```bash
curl -fsSL https://raw.githubusercontent.com/yuanmingyi/zai-deploy/main/install.sh | \
  ZAI_DEPLOY_VERSION=v0.2.0 ZAI_DEPLOY_INSTALL_DIR=/usr/local/bin sh
```

To upgrade, run the same command again, then refresh the installed skills with
`zai-deploy skills install --force`. To uninstall, run `zai-deploy skills remove --agent all`
and delete the executable.

### Manual download

1. Download `zai-deploy-<version>-<os>-<arch>.tar.gz` (`os`: `darwin` or `linux`; `arch`:
   `arm64` or `x64`) and `SHA256SUMS` from the release page.
2. Verify: `shasum -a 256 -c SHA256SUMS --ignore-missing` (Linux: `sha256sum -c SHA256SUMS --ignore-missing`).
3. Extract and put `zai-deploy` on your `PATH`:
   `tar -xzf zai-deploy-*.tar.gz && mv zai-deploy-*/zai-deploy ~/.local/bin/`.

On macOS a file downloaded with a browser is quarantined and Gatekeeper refuses to open it
("cannot verify the developer"). The executable is ad-hoc signed, not notarized; remove
the quarantine flag once: `xattr -d com.apple.quarantine ~/.local/bin/zai-deploy`.
`install.sh` does this for you.

### Upgrading from the npm install

Earlier versions were installed with `npm install -g github:yuanmingyi/zai-deploy`. That
no longer works. Remove the old copy, install the executable, and rewrite the skills:

```bash
npm uninstall -g zai-deploy
curl -fsSL https://raw.githubusercontent.com/yuanmingyi/zai-deploy/main/install.sh | sh
zai-deploy skills install --force   # add the --agent/--scope you used before
```

## Configuration

All configuration comes from environment variables. Get your API key from your GLM Coding
Plan account on the platform that matches `ANTHROPIC_BASE_URL`: Zhipu
([open.bigmodel.cn](https://open.bigmodel.cn)) or Z.ai (`api.z.ai`).

| Variable | Used by | Meaning |
| --- | --- | --- |
| `ANTHROPIC_AUTH_TOKEN` | `usage`, `feedback submit`; fallback for the deploy commands | GLM Coding Plan API key. |
| `ANTHROPIC_BASE_URL` | `usage`, `feedback submit`; deploy base URL fallback; guide language | Must be `https://api.z.ai/api/anthropic` or `https://open.bigmodel.cn/api/anthropic`. |
| `ZAI_API_TOKEN` | deploy commands | Deploy API token. Takes precedence over `ANTHROPIC_AUTH_TOKEN` and the login credential. |
| `ZAI_API_BASE_URL` | deploy commands | Deploy API base URL. Default: `ANTHROPIC_BASE_URL` with `/anthropic` replaced by `/cc-deploy`, or `https://open.bigmodel.cn/api/cc-deploy` when neither is set. |
| `ZAI_PROJECT_SETTINGS_PATH` | deploy commands | Per-project deploy state file, resolved against the project directory. Default `.zai/deploy/tcb-settings.json`. |
| `ZAI_DEPLOY_LANG` | `skills print` | Default guide language: `en` or `zh-CN`. Without it, the default is `zh-CN` for the Zhipu platform and `en` otherwise. |
| `ZAI_DEPLOY_DEBUG` | `up` | Set to `1` to add a debug-logs section to the deploy report. |
| `ZAI_DEPLOY_LOGIN` | `login`, deploy commands | Set to `1` to enable browser login (`zai-deploy login`) and use its stored credential. Off by default until the login service is available; API Key variables keep working either way. |
| `XDG_CONFIG_HOME` | `login` | Directory for the login credential (default `~/.config`). |

The deploy commands ("deploy commands" above: `up`, `status`, `delete`, `access share`,
`db status`, `db sync`) authenticate with `ZAI_API_TOKEN`, then `ANTHROPIC_AUTH_TOKEN`, then
the login credential (only while `ZAI_DEPLOY_LOGIN=1`).

Example:

```bash
export ANTHROPIC_BASE_URL="https://open.bigmodel.cn/api/anthropic"
export ANTHROPIC_AUTH_TOKEN="your-api-key"
zai-deploy doctor
```

`doctor` checks whether each value is present and how the deploy commands authenticate
(API Key or login, and whether the login has expired). It never prints the token.

### Files written by the CLI

- `<project>/.zai/deploy/tcb-settings.json` (or `ZAI_PROJECT_SETTINGS_PATH`): the remote project ID
  and deployment records for that project. `up`, `status`, `delete`, `access share` and the
  database commands read it.
- `${XDG_CONFIG_HOME:-~/.config}/zai-deploy/credentials.json` (mode 0600, directory 0700):
  written by `login`. It holds the login token; it is only sent to the deploy API it was
  issued for.
- Skill and subagent files written by `skills install` / `setup agent` (see [Install as agent skills](#install-as-agent-skills)).

## Commands

Run `zai-deploy schema` to list every command, or `zai-deploy schema "<command>"` (or
`zai-deploy <command> --help`) to get the machine-readable option list for one command.
Commands marked *mutating* change remote state.

| Command | Mutating | Purpose |
| --- | --- | --- |
| `version` | | Print the CLI name, version, JSON schema version and Node.js version. |
| `doctor` | | Check Node.js, how the CLI is authenticated (API Key or login, and expiry), platform detection and the bundled guides. |
| `schema [command]` | | Describe commands, options, exit codes and the JSON envelope. |
| `usage` | | Query model usage, tool usage and quota limits for the last 24 hours. |
| `feedback submit` | yes | Submit case feedback for the current conversation. |
| `login` | yes | Log in through the browser and save the credential (only with `ZAI_DEPLOY_LOGIN=1`). |
| `up` | yes | Deploy the project directory (any language, or a static site) and return the final report. A first deploy asks to confirm the new project. |
| `status` | | Get the status and URL of the project's last deployment, including a paused environment. |
| `delete` | yes | Delete a project with all its deployments. |
| `access share` | yes | Create a signed, time-limited link to the project's site. |
| `db status` | | Check migration status of an existing managed database binding. |
| `db sync` | yes | Apply checked-in migrations to an existing managed database binding. |
| `setup agent` | yes | Install the bundled skills and subagents, then check that the CLI is logged in. |
| `skills list` | | List the skill and agent guides bundled with this CLI version. |
| `skills print <name>` | | Print a bundled guide as Markdown. |
| `skills install` | yes | Install the bundled guides as skills and subagents for Claude Code, Codex, Antigravity, ZCode, OpenCode, Pi, Hermes, OpenClaw, DeepSeek Harness, Cursor or Gemini CLI. |
| `skills remove` | yes | Remove the skills and subagents that `skills install` wrote. |

The old names (`deploy run`, `deploy static`, `deploy status`, `deploy delete`,
`deploy db-status`, `deploy db-sync`, `skill ...`) were removed and return
`UNKNOWN_COMMAND`. Skills installed by an older version call them: run
`zai-deploy setup agent --force` again after upgrading.

`zai-deploy` with no arguments, `--help` or `-h` is the same as `schema`. `--version` / `-v`
is the same as `version`.

### Global options

These work on every command:

| Option | Meaning |
| --- | --- |
| `--output json\|text` | Output format. Default `json`. `skills print` defaults to raw Markdown. |
| `--payload '<json>'` | All command options as one JSON object with camelCase keys. A flag cannot be given both here and on the command line. |
| `--help` | Print this command's schema. |

Flags accept their camelCase name and a kebab-case alias, for example `--appName` or `--app-name`.

### `usage`

| Option | Meaning |
| --- | --- |
| `--fields <paths>` | Comma-separated dotted paths to keep in `data`, e.g. `quotaLimit.limits`. |

### `feedback submit`

| Option | Meaning |
| --- | --- |
| `--feedback <text>` | Required. Feedback text. |
| `--context <text>` | Required. Conversation summary plus the full conversation history. |
| `--code-type <lang>` | Programming language, e.g. `javascript`. |
| `--happened-time <time>` | When the issue happened, e.g. `2025-12-10 11:15:00`. |
| `--request-id <id>` | Request or session ID. |
| `--dry-run` | Validate inputs and report what would happen without sending anything. |

### `login`

Only available with `ZAI_DEPLOY_LOGIN=1`. Starts a one-time listener on `127.0.0.1`,
prints the authorize URL on stderr and opens it in the browser. After you click
**Authorize**, the CLI exchanges the code (OAuth with PKCE) and saves the credential to
`${XDG_CONFIG_HOME:-~/.config}/zai-deploy/credentials.json` (mode 0600). A login session has
the same permissions as your web session. When the deploy API answers 401, the CLI renews
the session once; if that fails, run `zai-deploy login` again.

| Option | Meaning |
| --- | --- |
| `--no-browser` | Only print the authorize URL. |

### `up`

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Absolute path of the project directory (default: current directory). |
| `--path <path>` | Deploy entry path inside the project (directory or HTML file). |
| `--language`, `--version`, `--framework` | Runtime language, version and framework overrides. |
| `--serviceRoot <path>` | Service root override. |
| `--buildCommand`, `--startCommand` | Build and start command overrides. |
| `--output-dir <path>` | Build output directory override. |
| `--runtimeKind static\|process` | Runtime kind override. |
| `--staticIndexFile <path>` | Static index file override. |
| `--databaseMode managed\|external\|skip` | Database handling. |
| `--databaseType mysql\|postgresql` | Managed database type. |
| `--databaseSync auto\|check\|apply\|skip` | Deploy-time migration gate (default `auto`). |
| `--databaseSyncConfirm` | Confirm applying migrations with `--databaseSync apply`. |
| `--databaseBindingId <id>` | External database binding ID. |
| `--databaseFramework`, `--databaseMigrationCommand` | Migration framework and command overrides. |
| `--agentWorkDir <abs-path>` | Reuse the work directory from a previous result. |
| `--appName <name>` | Override the remote app name. |
| `--pollIntervalMs <ms>` | Task polling interval in milliseconds. |
| `--plain` | Deploy a folder with `index.html` as raw static files. |
| `--index-file <file.html>` | Deploy raw static files with this HTML file (inside `--cwd`) served as `index.html`. |
| `--yes` | Confirm creating a new project on a first deploy. |
| `--publicAccess` | Request public access (sends `publicAccess: true`); the server decides the access mode. |
| `--dry-run` | Validate inputs locally; no build, upload or network call. |

A folder with `index.html` or a supported static frontend build is deployed as a static
site without extra flags. When the directory has no deployed project yet, `up` first returns
`needsUserInput` with `stage: "confirmTarget"` and the project it would create; rerun with
`--yes` after the user agrees. With an existing project it prints the target on stderr.

The result contains the deploy fields at the top level of the envelope, including
`finalReport` (a formatted report). If the CLI cannot decide something on its own, the
result has `needsUserInput` and exits 0. Ask the user, then run again with the matching
override. A new site is not public by default; `expectedAccessDenied: true` means the
site returned the expected denied status to this machine and the platform health check
verified it.

### `status`

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Project directory. |

When the hosting environment is paused, the result has `suspended` (`reason` and
`message`), for example when the free credits of this billing cycle are used up.

### `access share`

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Project directory (default: current directory). |
| `--projectId <id>` | Remote project ID instead of the one recorded for `--cwd`. |
| `--ttl 1h\|24h\|7d` | Link lifetime (default `1h`). |
| `--dry-run` | Validate inputs only. |

Returns `data.url` and `data.expiresAt`. The server signs the link; nothing is
redeployed. Anyone with the link can open the site until it expires. A site deployed
before share links existed returns `RUNTIME_UPGRADE_REQUIRED`: run `up` once, then retry.

### `delete`

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Project directory. |
| `--preview` | Read-only: resolve the project and return the confirmation prompt (or the remote project list). Run this first. |
| `--projectId <id>`, `--projectName <name>` | Project to delete, taken from the preview list. |
| `--dry-run` | Validate inputs only. |

### `db status` and `db sync`

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Project directory. |
| `--appName <name>` | Override the remote app name. |
| `--projectId <id>` | Remote project ID. |
| `--bindingId <id>` | Database binding ID. |
| `--framework`, `--migrationCommand` | Migration framework and command overrides. |
| `--agentWorkDir <abs-path>` | Reuse a previous work directory. |
| `--confirm` | `db sync` only: apply the migrations. Without it, `db sync` changes nothing and asks you to review `db status` first and rerun with `--confirm`. |
| `--dry-run` | `db sync` only: validate inputs only. |

### `skills list` and `skills print`

The CLI ships Markdown guides (in English and Simplified Chinese) that tell an agent how
to drive each workflow: `usage-query-skill`, `usage-query-agent`, `case-feedback-skill`,
`case-feedback-agent`, `hosting-skill`, `status-skill`, `delete-project-skill`, `deploy-arbitrary`,
`db-status`, `db-sync`.

| Option (`skills print`) | Meaning |
| --- | --- |
| `<name>` | Required. Guide name from `skills list`. |
| `--lang en\|zh-CN` | Guide language. |
| `--expect-version <semver>` | CLI version the caller expects. A mismatch adds a warning banner. |
| `--strict` | With `--expect-version`, fail with `VERSION_MISMATCH` (exit 6) instead of warning. |

### Install as agent skills

`skills install` writes the bundled guides into an agent's own skill and subagent
directories, so the agent can use them without the plugins. Skill guides become skills
(`<name>/SKILL.md`); agent guides become subagents. Every file gets a `name` with the
`zai-` prefix and a `description` (what it does and when to use it); the guide text follows
in the chosen language. The installed files run the CLI as plain `zai-deploy`, so it must
be on the agent's `PATH`: install it first (see [Installation](#installation)). Rerun
`skills install --force` after upgrading the CLI to refresh the guides.

| Option | Meaning |
| --- | --- |
| `--agent <list>` | `claude-code`, `codex`, `antigravity`, `zcode`, `opencode`, `pi`, `hermes`, `openclaw`, `dsh`, `cursor`, `gemini-cli`, comma-separated, or `all`. Default `claude-code`. |
| `--scope user\|project` | `user` (default): directories under your home directory. `project`: directories under `--cwd`. |
| `--cwd <abs-path>` | Project directory for `--scope project` (default: current directory). |
| `--guides <list>` | Guide names from `skills list`, comma-separated. Default: all ten. |
| `--lang en\|zh-CN` | Same default as `skills print`. |
| `--dry-run` | Only list the files that would be written. |
| `--force` | Overwrite existing files whose content differs. Without it they are skipped and reported as conflicts. |

The result lists each file with its `path`, `action` (`created`, `overwritten` or
`skipped` with `reason: "exists"` or `"identical"`), the `agents` it was written for and,
when other supported agents read the same file, `sharedWith`. Agents without subagent
files (Pi, Hermes, OpenClaw, DeepSeek Harness) get only the skill guides; the skipped agent
guides are listed in `unsupported` and in a warning. `skills remove` takes the same
`--agent`, `--scope`, `--cwd`, `--guides` and `--dry-run` options and removes only files that
carry the `zai-deploy` marker comment (`action: "removed"`); other files are skipped.

Where the files go (`~` is your home directory, `.` is `--cwd`):

| Agent (`--agent`) | Product | Skills (user / project) | Subagents (user / project) | Sources |
| --- | --- | --- | --- | --- |
| `claude-code` | Anthropic Claude Code | `~/.claude/skills` / `./.claude/skills` | `~/.claude/agents/*.md` / `./.claude/agents/*.md` | [skills](https://code.claude.com/docs/en/skills), [subagents](https://code.claude.com/docs/en/sub-agents) |
| `codex` | OpenAI Codex | `~/.agents/skills` / `./.agents/skills` | `~/.codex/agents/*.toml` / `./.codex/agents/*.toml` | [skills](https://learn.chatgpt.com/docs/build-skills), [subagents](https://learn.chatgpt.com/codex/agent-configuration/subagents) |
| `antigravity` | Google Antigravity | `~/.gemini/config/skills` / `./.agents/skills` | `~/.gemini/config/agents/*.md` / `./.agents/agents/*.md` | [skills](https://antigravity.google/docs/skills), [subagents](https://antigravity.google/docs/subagents) |
| `zcode` | Zhipu ZCode | `~/.zcode/skills` / `./.zcode/skills` | `~/.zcode/agents/*.md` / `./.zcode/agents/*.md` | [skills](https://zcode.z.ai/cn/docs/skill), [subagents](https://zcode.z.ai/cn/docs/subagents) |
| `opencode` | OpenCode | `~/.agents/skills` / `./.agents/skills` | `~/.config/opencode/agents/*.md` / `./.opencode/agents/*.md` (`mode: subagent`) | [skills](https://opencode.ai/docs/skills/), [agents](https://opencode.ai/docs/agents/) |
| `pi` | Pi coding agent (earendil-works/pi) | `~/.agents/skills` / `./.agents/skills` | none | [skills](https://github.com/earendil-works/pi/blob/main/packages/coding-agent/docs/skills.md) |
| `hermes` | Nous Research Hermes Agent | `~/.hermes/skills` / `./.agents/skills` | none | [skills](https://github.com/NousResearch/hermes-agent/blob/main/apps/docs/content/en/user-guide/features/skills.md) |
| `openclaw` | OpenClaw | `~/.openclaw/skills` / `./.agents/skills` | none | [skills](https://github.com/openclaw/openclaw/blob/main/docs/tools/skills.md) |
| `dsh` | DeepSeek Harness | `~/.agents/skills` / `./.agents/skills` | none | [skills](https://github.com/deepseek-ai/deepseek-harness/blob/main/docs/subsystems/skills.md) |
| `cursor` | Cursor Agents Window (docs now at docs.grok.com, "Grok Build") | `~/.agents/skills` / `./.agents/skills` | `~/.cursor/agents/*.md` / `./.cursor/agents/*.md` | [skills](https://cursor.com/docs/context/skills), [subagents](https://cursor.com/docs/context/subagents) |
| `gemini-cli` | Google Gemini CLI | `~/.agents/skills` / `./.agents/skills` | `~/.gemini/agents/*.md` / `./.gemini/agents/*.md` | [skills](https://github.com/google-gemini/gemini-cli/blob/main/docs/cli/skills.md), [subagents](https://github.com/google-gemini/gemini-cli/blob/main/docs/core/subagents.md) |

Every skill is `<dir>/zai-*/SKILL.md` with YAML frontmatter `name` and `description`
(Agent Skills format); every Markdown subagent is `zai-*.md` with the same frontmatter and
the guide as its body. Codex subagents are TOML files (`name`, `description`,
`developer_instructions`). Start a new session (or reload skills) after installing.

**Shared directories.** Several agents officially read the Agent Skills directories
`~/.agents/skills` (Codex, OpenCode, Pi, DeepSeek Harness, Cursor, Gemini CLI) and
`./.agents/skills` (Codex, Antigravity, OpenCode, Pi, Hermes, OpenClaw, DeepSeek Harness,
Cursor, Gemini CLI), so each skill is written
there once for all of them. `skills remove` keeps a file in a shared directory while any
other agent that reads it is not part of the uninstall (`reason: "shared"`, with
`sharedWith`); pass all of those agents in `--agent`, or `--agent all`, to remove it.
Agent notes:

- Hermes loads project skills only after `hermes skills trust`; Pi asks for project trust.
- OpenClaw's project scope is its agent workspace: pass the workspace as `--cwd`.
- Cursor and OpenCode also read `.claude/skills`, and Cursor reads `.claude/agents`, so
  installing for Claude Code as well gives them a second copy with the same name.
- ZCode skills go into `.zcode`, so if `./.agents/skills` also holds them (for example
  after `--agent all`), ZCode reports a duplicate-name diagnostic and loads one copy.

```bash
# Claude Code, personal (default)
zai-deploy skills install

# Codex, Chinese guides, preview first
zai-deploy skills install --agent codex --lang zh-CN --dry-run
zai-deploy skills install --agent codex --lang zh-CN

# Antigravity, only into this project
zai-deploy skills install --agent antigravity --scope project --cwd "$PWD"

# Every supported agent; replace files from an older version
zai-deploy skills install --agent all --force

# Remove what was installed
zai-deploy skills remove --agent all
```

## Examples

```bash
# Check the environment
zai-deploy doctor --output text

# Usage, keeping only the quota limits
zai-deploy usage --fields quotaLimit.limits

# Validate a deploy without building or uploading anything
zai-deploy up --cwd "$PWD" --dry-run

# Deploy with a managed PostgreSQL database
zai-deploy up --cwd "$PWD" --yes --databaseMode managed --databaseType postgresql

# Same options as one JSON payload
zai-deploy up --payload '{"cwd":"/abs/project","appName":"demo","yes":true}'

# Share the site for 24 hours
zai-deploy access share --cwd "$PWD" --ttl 24h

# Last deployment status, as text
zai-deploy status --cwd "$PWD" --output text

# Delete: preview first, then delete the chosen project
zai-deploy delete --cwd "$PWD" --preview
zai-deploy delete --cwd "$PWD" --projectId <id>

# Database migrations: review pending migrations, then apply
zai-deploy db status --cwd "$PWD"
zai-deploy db sync --cwd "$PWD" --confirm

# Print the deploy agent guide in Chinese
zai-deploy skills print deploy-arbitrary --lang zh-CN
```

## Output format

By default each run writes one JSON object (the envelope) on a single line to stdout:

```json
{
  "success": true,
  "cliVersion": "0.1.0",
  "schemaVersion": 1,
  "command": "up",
  "data": {},
  "summary": "Dry run: up arguments are valid; nothing was built, uploaded or changed.",
  "warnings": [],
  "error": null
}
```

| Field | Type | Meaning |
| --- | --- | --- |
| `success` | boolean | Whether the command succeeded. |
| `cliVersion` | string | CLI version. |
| `schemaVersion` | integer | Envelope schema version (currently `1`). |
| `command` | string | Resolved command name. |
| `data` | object | Command-specific result. Deploy commands put their result fields at the top level instead. |
| `summary` | string, optional | Human-readable summary. |
| `warnings` | string[] | Warnings. They are also printed to stderr. |
| `error` | `null` or object | `{ code, message, retryable, hint, details? }` on failure. |

Error output on failure:

```json
{"success":false,"cliVersion":"0.1.0","schemaVersion":1,"command":"usage","error":{"code":"AUTH_TOKEN_MISSING","message":"ANTHROPIC_AUTH_TOKEN is not set","retryable":false,"hint":"Set it and retry: export ANTHROPIC_AUTH_TOKEN=\"your-token-here\""},"warnings":[]}
```

`--output text` prints the report, summary or message (or the pretty-printed `data`) to stdout,
and prints errors and hints to stderr.

## Exit codes

| Code | Meaning | Error codes |
| --- | --- | --- |
| 0 | Success, including `needsUserInput` results | |
| 1 | Command failed | `DEPLOY_FAILED`, `INTERNAL_ERROR`, `NO_PROJECT`, `LOGIN_TIMEOUT`, `RUNTIME_UPGRADE_REQUIRED` |
| 2 | Usage error | `INVALID_ARGUMENT`, `UNKNOWN_COMMAND`, `SKILL_NOT_FOUND` |
| 3 | Configuration error | `AUTH_TOKEN_MISSING`, `BASE_URL_MISSING`, `UNSUPPORTED_BASE_URL`, `FEATURE_DISABLED` |
| 4 | Remote API error | `API_ERROR` |
| 5 | Network error (retryable) | `NETWORK_ERROR` |
| 6 | Version mismatch | `VERSION_MISMATCH` (`skills print --strict`) |


## License

[Apache-2.0](LICENSE)
