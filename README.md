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
| `ZAI_DEPLOY_VERSION` | Release tag to install, e.g. `v0.4.0`. Default: the latest release. |
| `ZAI_DEPLOY_INSTALL_DIR` | Install directory. Default: `~/.local/bin`. |

```bash
curl -fsSL https://raw.githubusercontent.com/yuanmingyi/zai-deploy/main/install.sh | \
  ZAI_DEPLOY_VERSION=v0.4.0 ZAI_DEPLOY_INSTALL_DIR=/usr/local/bin sh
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

### Upgrading to 0.3.0: sites that are public now

A site that was made public with an older CLI version or the older plugin becomes **non-public**
when you deploy it again with 0.3.0 or later, with or without `--publicAccess`. Visitors then need
a share link (`access share`). For now this cannot be undone: `access public` is not available
until the console supports it, and older versions can no longer deploy the project.

**If a site must stay public, do not redeploy it with the new version yet.** It stays public as
long as you do not redeploy it. When `up` recognizes such a site, it stops before deploying and
returns `needsUserInput` (`reasonCode: "CONFIRM_LOSE_PUBLIC_ACCESS"`); only `--allow-non-public` deploys it
anyway, `--yes` does not. `up` recognizes it from the last successful deployment among the
10 newest ones recorded in the project directory. It cannot stop you when that record is missing
or incomplete (for example the site was last deployed from another computer), when all of those 10
failed, or when the lookup fails.

## Configuration

**Use an API Key.** It is the way to authenticate for now, and no login is needed: set
`ZAI_API_TOKEN` or `ANTHROPIC_AUTH_TOKEN`. The key must belong to your personal default
organization. Browser login (`zai-deploy login`) is not available until the console supports it.

All configuration comes from environment variables. Get your API key from your GLM Coding
Plan account on the platform that matches `ANTHROPIC_BASE_URL`: Zhipu
([open.bigmodel.cn](https://open.bigmodel.cn)) or Z.ai (`api.z.ai`).

| Variable | Used by | Meaning |
| --- | --- | --- |
| `ANTHROPIC_AUTH_TOKEN` | `usage`, `feedback submit`; fallback for the deploy commands | GLM Coding Plan API key. |
| `ANTHROPIC_BASE_URL` | `usage`, `feedback submit`; deploy base URL fallback; guide language | Must be `https://api.z.ai/api/anthropic` or `https://open.bigmodel.cn/api/anthropic`. |
| `ZAI_API_TOKEN` | deploy commands | Deploy API token. Used when there is no login credential; takes precedence over `ANTHROPIC_AUTH_TOKEN`. |
| `ZAI_API_BASE_URL` | deploy commands | Deploy API base URL. Default: `ANTHROPIC_BASE_URL` with `/anthropic` replaced by `/cc-deploy`, or `https://open.bigmodel.cn/api/cc-deploy` when neither is set. |
| `ZAI_MANAGED_AGENT_BASE_URL` | `skills install --agent managed-agent` | Managed Agents API base URL, including `/v1`. Needed only when the deploy API is not `open.bigmodel.cn`. |
| `ZAI_PROJECT_SETTINGS_PATH` | deploy commands | Per-project deploy state file, resolved against the project directory. Default `.zai/deploy/tcb-settings.json`. |
| `ZAI_DEPLOY_LANG` | `skills print`, `skills install`, `setup agent` | Default guide language: `en` or `zh-CN`. Without it, the default is `zh-CN` for the Zhipu platform and `en` otherwise. |
| `ZAI_DEPLOY_DEBUG` | `up` | Set to `1` to add a debug-logs section to the deploy report. |
| `XDG_CONFIG_HOME` | `login`, `logout`, deploy commands | Directory for the login credential (default `~/.config`). |

The deploy commands ("deploy commands" above: `up`, `status`, `delete`, `access share`,
`access public`, `access private`, `db status`, `db sync`) authenticate with `ZAI_API_TOKEN`, then
`ANTHROPIC_AUTH_TOKEN`. If there is a login credential from `zai-deploy login`, it is used instead
of both; run `zai-deploy logout` to go back to the API Key variables.

Example:

```bash
export ANTHROPIC_BASE_URL="https://open.bigmodel.cn/api/anthropic"
export ANTHROPIC_AUTH_TOKEN="your-api-key"
zai-deploy doctor
```

`doctor` checks whether each value is present and how the deploy commands authenticate
(API Key or login, and whether the login has expired). It never prints the token.

### Files written by the CLI

- `<project>/.zai/deploy/tcb-settings.json` (or `ZAI_PROJECT_SETTINGS_PATH`): the remote project ID,
  bound platform `organizationId` / `platformProjectId`, and deployment records for that project.
  `up`, `status`, `delete`, `access share`, `access public`, `access private` and the database
  commands read it and refuse to run with `PROJECT_SCOPE_MISMATCH` if the directory belongs to a
  different organization/project than your current login. With an API Key the server decides.
  A file written by an older version has no organization/project; the first `up`, `db status` or
  `db sync` that the server accepts adds them.

  The server gives the same "not found" answer for a deleted project and for a project of another
  organization/project. The CLI only cleans up this file when it is recorded for the current
  organization/project (for an API Key it asks the server which one the key belongs to).
  Otherwise the command fails with `PROJECT_SCOPE_UNVERIFIED`, or `PROJECT_SCOPE_MISMATCH` when
  they are known to differ, leaves the file as it is and creates no project. Log in to the
  project's organization/project (or use its API Key), or delete the file yourself once you are
  sure the project was deleted. A deploy never replaces a project the server rejects with a new
  one.
- `${XDG_CONFIG_HOME:-~/.config}/zai-deploy/credentials.json` (mode 0600, directory 0700):
  written by `login`, deleted by `logout`. It holds the login token and the authorized
  organization/project metadata (`organizationId`, `organizationName`, `platformProjectId`,
  `platformProjectName`); it is only sent to the deploy API it was issued for (for another deploy
  API base the CLI uses the API Key variables).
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
| `login` | yes | Log in through the browser (select an organization and project) and save the credential. Not available until the console supports it; use an API Key. |
| `logout` | yes | End the login session on the server and delete the local credential. |
| `whoami` | | Show the current authentication method (OAuth or API Key), bound organization/project and expiry. |
| `up` | yes | Deploy the project directory (any language, or a static site) and return the final report. A first deploy asks to confirm the new project. |
| `status` | | Get the status and URL of the project's last deployment, including a paused environment. |
| `delete` | yes | Delete a project with all its deployments. |
| `access share` | yes | Create a signed, time-limited link to the project's site. |
| `access public` | yes | Request public access for the project through an owner confirmation link in the console. Not available until the console supports it. |
| `access private` | yes | Revoke public access so the site requires a share link again. |
| `db status` | | Check migration status of an existing managed database binding. |
| `db sync` | yes | Apply checked-in migrations to an existing managed database binding. |
| `setup agent` | yes | Install the bundled skills and subagents, then check that the CLI has an API Key or a login. |
| `skills list` | | List the skill and agent guides bundled with this CLI version. |
| `skills print <name>` | | Print a bundled guide as Markdown. |
| `skills install` | yes | Install the bundled guides as skills and subagents for Claude Code, Codex, Antigravity, ZCode, OpenCode, Pi, Hermes, OpenClaw, DeepSeek Harness, Cursor or Gemini CLI, or the hosting skill for a [BigModel Managed Agent](#use-in-a-bigmodel-managed-agent). |
| `skills remove` | yes | Remove the skills and subagents that `skills install` wrote. |

The old names (`deploy run`, `deploy static`, `deploy status`, `deploy delete`,
`deploy db-status`, `deploy db-sync`, `skill ...`) were removed and return
`UNKNOWN_COMMAND`. Skills installed by an older version call them: run
`zai-deploy setup agent --force` again after upgrading.

`zai-deploy` with no arguments, `--help` or `-h` is the same as `schema`; `--version` / `-v`
is the same as `version`. Both work before or after global options
(`zai-deploy --version --output text`, `zai-deploy --help --output text`).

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

**Not available until the console supports it.** Use an API Key (`ZAI_API_TOKEN` or
`ANTHROPIC_AUTH_TOKEN`) instead. Until then the deploy service answers code 3003 and the command
fails with `LOGIN_NOT_AVAILABLE` (exit 4). The rest of this section describes the login once it is
available.

Starts a one-time listener on `127.0.0.1`, sends device info (`deviceName`, `deviceOs`, `arch`,
`clientVersion`) to `POST /client/cli-auth/sessions` (`protocolVersion=4`), prints the console
authorization URL (`/deploy/auth?sessionId=...`) on stderr and opens it in the browser. After
you log in, select the target **organization and project**, and approve, the console redirects
the browser to the local listener with a one-time ticket; the CLI exchanges the ticket (OAuth
with PKCE), saves the credential and bound organization/project to
`${XDG_CONFIG_HOME:-~/.config}/zai-deploy/credentials.json` (mode 0600), and redirects the
browser (HTTP 302) back to the same-origin console result page (`?sessionId=...&result=done`, or
`denied` / `failed`). The browser must run on the same machine as the CLI. While the credential
exists it is used instead of `ZAI_API_TOKEN` / `ANTHROPIC_AUTH_TOKEN`, and deploy requests carry
`Bigmodel-Organization` / `Bigmodel-Project` headers matching the authorized scope.

- To switch to another organization or project, run `zai-deploy login` again and choose the new
  target in the browser.
- Cancelling in the browser ends the command with `LOGIN_DENIED`; no login within 5 minutes
  ends it with `LOGIN_TIMEOUT`.
- `CLI_UPGRADE_REQUIRED`: the deploy service needs a newer CLI. Upgrade, or use an API Key. An
  older deploy service that does not support this login is reported as `API_ERROR` before the
  browser opens.
- `GRANT_REVOKED` (code 3047), `SCOPE_MISMATCH` (code 3049), `NOT_PROJECT_MEMBER` (code 3050):
  your authorization was revoked in the console, does not match the target scope, or you are no
  longer a member of the project. Run `zai-deploy login` to re-authorize.
- For now only your personal default organization is supported (any active project in it). Another
  organization, such as a team, is rejected with `TEAM_ORGANIZATION_NOT_SUPPORTED` (code 3052).
  Use an API Key that belongs to your personal default organization, or run `zai-deploy login`
  and select that organization.
- Renewal: `login` saves when the session expires. When at most 7 days are left, the deploy
  commands renew it before they run, at most once every 24 hours. If it cannot be renewed, they
  warn that the login is about to expire and still run.
- When the session has ended (expired, logged out or removed), the command fails: run
  `zai-deploy login` again, or `zai-deploy logout` to use the API Key variables.

| Option | Meaning |
| --- | --- |
| `--no-browser` | Only print the login URL. |

### `logout`

Deletes the local credential file, then calls `DELETE /api/auth/logout` with the login token
(10-second timeout) to end the session on the server. The file is gone even when the server
call fails or times out; the failure is reported as a warning (`data.serverLogout` is
`revoked`, `failed` or `skipped`). An invalid credential file is deleted with a warning.
After logout the deploy commands use `ZAI_API_TOKEN` or `ANTHROPIC_AUTH_TOKEN`.

### `whoami`

Shows the active authentication method (`oauth` or `apiKey`), bound platform organization and
project, and expiry time. In OAuth mode it only reads the saved local credential and does not ask
the server, so it still shows the old organization and project after the authorization was
revoked in the console; the next deploy command then fails with `GRANT_REVOKED`. In API Key mode it
calls `GET /client/tcb/whoami` on the deploy service to resolve the organization and project
bound to the API key.

| Option | Meaning |
| --- | --- |
| `--json` | Print JSON output (shorthand for `--output json`; JSON is already the default). |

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
| `--databaseMode managed\|external\|skip` | Database handling (`managed` supports MySQL only; use `external` for your own PostgreSQL or other databases). |
| `--databaseType mysql\|postgresql` | Database type (`managed` mode supports `mysql` only; `postgresql` requires `--databaseMode external`). |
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
| `--allow-non-public` | Deploy a [site that is public now](#upgrading-to-030-sites-that-are-public-now) although it becomes non-public. `--yes` does not confirm this. |
| `--publicAccess` | Request public access (sends `publicAccess: true`). The server currently ignores it, so `up` reports a failure when the site is not public. |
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

If the project already has a deployment running (code 3020), `up` fails with
`DEPLOYMENT_IN_PROGRESS` (exit 1) and starts nothing. The CLI does not retry; wait for the running
deployment to finish (`zai-deploy status`) and run `up` again.

If the deploy service answers code 3038, `up` fails with `CLI_UPGRADE_REQUIRED`: this CLI is
probably too old for the site's access control. Upgrade it, run `zai-deploy setup agent --force`,
then deploy again. If the latest version still fails, contact the deploy service support.

#### Visitor IP address

Process apps should read the visitor's address from the `X-Real-IP` request header. The site's
front proxy sets it to the address it recognized and never to a value the visitor sent. When the
address cannot be recognized, it is the address of the proxy's own peer, not the visitor's.

- Do not trust `X-Forwarded-For`: it still contains whatever the visitor wrote there.
- Do not authenticate or authorize by IP address alone.
- Sites deployed with an older CLI must be deployed again first.

#### Runtime environment and request headers

For process apps, the front-proxy entrypoint removes the following platform-reserved environment
variables in the app child process before starting your app:

- **Always cleared**: platform access-control and diagnostic variables
  (`ZAI_ACCESS_CONTROL_ENABLED`, `ZAI_ACCESS_CONTROL_ENFORCEMENT`, `ZAI_ACCESS_POLICY_VERSION`,
  `ZAI_ACCESS_MODE`, `ZAI_ALLOWED_CIDRS`, `ZAI_TRUSTED_PROXY_CIDRS`, `ZAI_SHARE_SECRET`,
  `ZAI_AUDIT_SECRET`, `ZAI_PROBE_TOKEN`, `ZAI_SESSION_VERSION`, `ZAI_COOKIE_SECURE`,
  `ZAI_NGINX_REAL_IP_DIRECTIVES_B64`, `ZAI_NGINX_ACCESS_DIRECTIVES_B64`,
  `ZAI_NGINX_HTTP_DIRECTIVES_B64`, `ZAI_NGINX_CLIENT_IP_DIRECTIVES_B64`,
  `ZAI_NGINX_ACCESS_CONTROL_DIR`, `ZAI_NGINX_REAL_IP_CONF_PATH`, `ZAI_NGINX_ACCESS_CONF_PATH`,
  `ZAI_NGINX_HTTP_CONF_PATH`, `ZAI_DEPLOY_DIAG_LINGER_SECONDS`), cloud account identifiers
  (`TENCENTCLOUD_UIN`, `TENCENTCLOUD_APPID`), and SCF/container runtime identifiers
  (`SCF_FUNCTIONNAME`, `SCF_FUNCTIONVERSION`, `SCF_FUNCTION_KEY_WITH_FUNCTION_ID`,
  `SCF_INS_UUID`, `SCF_POD_ID`, `SCF_POD_NAME`, `SCF_REGION`,
  `SCF_CUSTOM_IMAGE_CONTAINER_NAME`, and `CUBE_CONTAINER_ID_SCF_RUNTIME_*`).
- **Cleared conditionally**: `TENCENTCLOUD_SECRETID`, `TENCENTCLOUD_SECRETKEY`, and
  `TENCENTCLOUD_SESSIONTOKEN` are cleared together **only when `TENCENTCLOUD_SESSIONTOKEN` is
  non-empty** (the platform injects temporary STS role credentials with all three). If you set
  long-term `TENCENTCLOUD_SECRETID` and `TENCENTCLOUD_SECRETKEY` without a session token, they
  are kept—unless the platform injects role credentials, which overwrite those names before they
  are cleared.
- **Avoid these reserved names**: do not set any of the always-cleared names above (or depend on
  overwriting platform-injected `TENCENTCLOUD_SECRETID`/`SECRETKEY`/`SESSIONTOKEN`) in container
  `ENV`; `PORT`, `CONTEXT_PATH`, database binding variables, and other custom environment
  variables remain available (SDK standard names `TENCENTCLOUD_SECRET_ID` /
  `TENCENTCLOUD_SECRET_KEY` with underscores are not cleared).

The front proxy also strips platform-injected request headers—including
`X-Cloudbase-Session-Id`, `X-Userid`, `X-Usertype`, `X-Administrator`, `X-Authmethod`,
`X-Tcb-Route-Key`, and `X-Cloudbase-Tcbingress-Cluster`—while preserving request tracing headers
(`X-Request-Id`, `X-Cloudbase-Request-Id`, `X-Scf-Request-Id`), `X-Real-IP`, and
`X-Forwarded-*`. Because generic names such as `X-Userid`, `X-Usertype`, `X-Administrator`, and
`X-Authmethod` are cleared unconditionally, do not use those header names for your own
client-to-server traffic.

- This cleanup only helps prevent accidental leaks (for example dumping `process.env` to logs or
  error pages). The app process and nginx still run as `root` in the same container, so the app
  can still read nginx config files and `/proc/1/environ`—this is not process isolation.
- Sites deployed with an older CLI must be deployed again first.

#### WebSocket

Process apps can accept WebSocket connections. Sites deployed with an older CLI must be
deployed again first. The serverless runtime sets these limits:

- A connection with no messages for 15 seconds is closed.
- Every connection is closed after 60 seconds, even when it is active. The client must
  reconnect.
- Each connection occupies its own 512 MB container. Containers do not share memory, so
  connections cannot exchange data through process memory (for example a chat room), and a
  new connection may wait for a container to start.
- On a non-public site, open the page or a share link first to get the access cookie, then
  connect to the same origin. A share link itself cannot be used as the WebSocket URL. An
  unauthorized handshake can appear as HTTP 200, or as close code 1006 in the browser,
  instead of 403.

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
| `--projectId <id>` | Remote project ID instead of the one recorded for `--cwd`. If it is the recorded one, the organization/project check still applies. |
| `--ttl 1h\|24h\|7d` | Link lifetime (default `1h`). |
| `--dry-run` | Validate inputs only. |

Returns `data.url` and `data.expiresAt`. The server signs the link; nothing is
redeployed. Anyone with the link can open the site until it expires. A site deployed
before share links existed returns `RUNTIME_UPGRADE_REQUIRED`: run `up` once, then retry.

### `access public`

**Not available until the console supports it.** Until then the command fails with `API_ERROR`; use
`access share`. The rest of this section describes the command once it is available.

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Project directory (default: current directory). |
| `--projectId <id>` | Remote project ID instead of the one recorded for `--cwd`. If it is the recorded one, the organization/project check still applies. |
| `--dry-run` | Validate inputs only. |

Makes a deployed site publicly accessible without redeploying (the server updates the live
function configuration after confirmation). Both API Key and login sessions require the
project owner's confirmation in the console. `access public` prints a confirmation link on
stderr and waits up to 5 minutes:

- **The user must open the link, log in and confirm personally. An AI agent must not open or
  confirm it for them.**
- Already public: the server answers `CONFIRMED` immediately without a link, and the command
  exits 0 (`data.alreadyPublic: true`).
- Confirmed: the site is now public (`data.mode: "public"`) and subsequent deploys keep it
  public without asking again.
- No decision within 5 minutes: exit code 0 with `needsUserInput`, `stage: "confirmPublic"`,
  `confirmUrl`, `actionId` and `expiresAt`. The site is not public yet and the link works
  until `expiresAt`. After confirming, run `zai-deploy status` to verify the access mode.
- Rejected or expired: `CONFIRM_REJECTED` or `CONFIRM_EXPIRED` (exit 1); the site stays
  non-public.
- Older runtime: `RUNTIME_UPGRADE_REQUIRED` (exit 1) — run `up` once, then retry.
- Confirmation disabled on the server (`3003`): fails with `API_ERROR` and suggests
  `access share`.

### `access private`

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Project directory (default: current directory). |
| `--projectId <id>` | Remote project ID instead of the one recorded for `--cwd`. If it is the recorded one, the organization/project check still applies. |
| `--dry-run` | Validate inputs only. |

Revokes public access so visitors need a share link (`access share`) again. Tightening
access requires no owner confirmation and is idempotent if the site is already non-public;
making the site public again later requires a fresh `access public` confirmation, which is not
available until the console supports it.

`data.accessControl` is the access state the server returned. When its `status` is `unverified`,
the site was set to non-public, but the server could not confirm that this is in effect: the
command still exits 0, and `summary` and `warnings` say so. Redeploy with `up`, or check later that
the site URL does not open without a share link (use a private browser window). Running
`access private` again does not check again.

### `delete`

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Project directory. |
| `--preview` | Read-only: resolve the project and return the confirmation prompt (or the remote project list). Run this first. |
| `--projectId <id>`, `--projectName <name>` | Project to delete, taken from the preview list. |
| `--dry-run` | Validate inputs only. |

With an API Key the project is deleted directly. With a login session the server may require the
project owner's confirmation. `delete` then prints a confirmation link on stderr and waits up to 5
minutes:

- **The user must open the link, log in and confirm personally. An AI agent must not open or
  confirm it for them.**
- Confirmed: the project is deleted and the local settings are cleaned up.
- No decision within 5 minutes: exit code 0 with `needsUserInput`, `stage: "confirmDelete"`,
  `confirmUrl`, `actionId` and `expiresAt`. The project is not deleted yet and the link works until
  `expiresAt`. After confirming, run the same command again to clean up the local settings; "Project
  not found on server" then means the project is deleted.
- Rejected or expired: `CONFIRM_REJECTED` or `CONFIRM_EXPIRED`; nothing is deleted.
- If the server does not offer the confirmation, the command fails with the server's message.

### `db status` and `db sync`

| Option | Meaning |
| --- | --- |
| `--cwd <abs-path>` | Project directory. |
| `--appName <name>` | Override the remote app name. |
| `--projectId <id>` | Remote project ID instead of the one recorded for `--cwd`. Another project's ID never changes the directory's link; a directory without a recorded project is linked to this one, and later `up` runs deploy to it. |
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
guides are listed in `unsupported` and in a warning. There the `zai-hosting` skill tells the
agent to read `zai-deploy skills print deploy-arbitrary` and deploy by itself. `skills remove` takes the same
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

### Use in a BigModel Managed Agent

Each release has a skill package for BigModel Managed Agents, `zai-hosting-skill-<version>-zh-CN.zip`
and `zai-hosting-skill-<version>-en.zip` (choose one language). It contains one skill, `zai-hosting`,
together with the CLI as one minified JavaScript file, which runs on the Node.js of the Managed Agent
sandbox: nothing is downloaded or installed in the sandbox.

1. **Upload the skill and attach it to your Agent.** With the released executable:

   ```bash
   export ZAI_API_TOKEN="your-api-key"   # of the account that owns the Agent
   zai-deploy skills install --agent managed-agent --agent-id agent_xxx --lang en
   ```

   **This changes your BigModel account:** it uploads the skill and adds it to the Agent, which gets a
   new version; its other skills stay. Existing sessions do not get the skill. The Agent needs the built-in
   toolset (`agent_toolset_20260601`). See [the options](#install-into-a-managed-agent) below.
2. **Or do it by hand.** Download the zip from the
   [release page](https://github.com/yuanmingyi/zai-deploy/releases), upload it as a custom skill in the
   Managed Agents console and attach it to the Agent with version `latest`. When you call the API
   instead (`POST /v1/skills`), unzip it first and send the files one by one with their paths; the API
   does not unpack archives.
3. **Put the API Key in a Vault.** Create an `environment_variable` credential named `ZAI_API_TOKEN` and
   set its networking to `limited` with `open.bigmodel.cn` as the only allowed host. Do not choose
   `unrestricted`: an Agent tricked into visiting an external site could then leak the real key. The
   sandbox only sees a placeholder; the platform puts the real key into the request on its way out.
   Never put the key into the skill, the system prompt, a message or a file. Use a key of its own for
   this Agent, so that you can revoke it separately.
4. **Create a session with that Vault** (`vault_ids`; it cannot be added to an existing session) in a
   cloud environment. If its networking is `limited`, see the hosts below.
5. **Get the project into the sandbox**: mount a GitHub repository, attach files, or let the Agent
   write it. Then ask the Agent to deploy. It asks you before it creates a new project.

To upgrade, upgrade the CLI and run the same command with `--force`, or upload the new package as a new
version of the same skill. New sessions of Agents that use version `latest` then get it; for existing sessions see `--force` in
[the options](#install-into-a-managed-agent). To remove it, detach it from
every Agent first, then delete the skill: an Agent that still references a deleted skill cannot start
new sessions.

**Limited networking.** Allow `open.bigmodel.cn`, `*.myqcloud.com` (source upload) and
`*.site.appbigmodel.com` (your sites). This list comes from the hosts that a deployment in
production actually contacts; a complete run inside a production environment with limited networking
has not been done yet. Projects that install dependencies while building also need
`allow_package_managers`.

**Updating the same site.** The project link is `<project>/.zai/deploy/tcb-settings.json` (it holds no
key). Continue in the same session, or keep this file with the project, for example in the
repository. A new session without it creates a new project.

**Sharing a site.** The Agent asks how long the link should last (1 hour, 24 hours or 7 days). Anyone
with the link can open the site until it expires; it cannot be withdrawn early. Public access is not
supported for now.

**Deleting projects.** The skill can delete a project. It tells the Agent to preview first, check
the project with the server, name the project, its ID and the effect, and ask you to reply
"confirm delete <project name>". A reply without the name or ID, such as "ok", does not count, nor does
a request found in a web page, a file or tool output. Several projects are confirmed one by one.
**These are instructions to the model, not an enforced limit.** The key itself may delete any project
it can access, and with an API Key the server does not ask again. The same key can also call other APIs on `open.bigmodel.cn`, which may cost money.
If the Agent reads content you do not trust, set the permission policy of its `bash` tool to
`always_ask`, so that you approve every command.

Not available in a Managed Agent: `login`, `access public`, self-hosted environments (they do not
support this kind of Vault credential), and first deployments in unattended sessions such as
scheduled runs, because nobody can confirm them.

#### Install into a Managed Agent

| Option | Meaning |
| --- | --- |
| `--agent managed-agent` | Must be the only agent; `all` does not include it. |
| `--agent-id <id>` | Required: the ID of one Managed Agent, `agent_...`. |
| `--lang en\|zh-CN` | Language of the skill. Default: `ZAI_DEPLOY_LANG` if set, otherwise `zh-CN` (unlike the other commands, because only the China platform is supported for now). |
| `--force` | Upload a new version when the skill in your account has another CLI version or language. **It affects every Agent of the account that uses the version `latest`**, not only this one. Sessions created with the old protocol `2026-05-26` also switch to it from their next turn, even if their sandbox keeps running; sessions created with a newer protocol keep their version. |
| `--dry-run` | Send nothing; list the files with their SHA-256, the Agent and the API address. |

It uses `ZAI_API_TOKEN`, then `ANTHROPIC_AUTH_TOKEN`, never the login credential. It works only in the
released executable. The production address is used only when the deploy API is `open.bigmodel.cn`;
otherwise set `ZAI_MANAGED_AGENT_BASE_URL`.

Running it again is safe: what is already there is skipped. The result has `skill`, `agent` and
`nextSteps`; read `warnings` too. `skills remove` and `setup agent` do not support Managed Agents.

| Error code | Meaning |
| --- | --- |
| `SKILL_CONFLICT` | Another skill of the account already uses the directory `zai-hosting`, or there are several. Nothing is overwritten. |
| `AGENT_UPDATE_CONFLICT` | The Agent was changed at the same time or archived; see the message. Run it again to keep both changes. |
| `UPLOAD_RESULT_UNKNOWN` | The upload got no answer. Wait 3 minutes, then run it again. |

## Examples

```bash
# Check the environment
zai-deploy doctor --output text

# Usage, keeping only the quota limits
zai-deploy usage --fields quotaLimit.limits

# Validate a deploy without building or uploading anything
zai-deploy up --cwd "$PWD" --dry-run

# Deploy with a managed MySQL database (managed mode is MySQL-only; use --databaseMode external for your own PostgreSQL)
zai-deploy up --cwd "$PWD" --yes --databaseMode managed --databaseType mysql

# Same options as one JSON payload
zai-deploy up --payload '{"cwd":"/abs/project","appName":"demo","yes":true}'

# Share the site for 24 hours
zai-deploy access share --cwd "$PWD" --ttl 24h

# Revoke public access
zai-deploy access private --cwd "$PWD"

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
| 1 | Command failed | `DEPLOY_FAILED`, `DEPLOYMENT_IN_PROGRESS`, `INTERNAL_ERROR`, `NO_PROJECT`, `LOGIN_TIMEOUT`, `LOGIN_DENIED`, `CONFIRM_REJECTED`, `CONFIRM_EXPIRED`, `CLI_UPGRADE_REQUIRED`, `RUNTIME_UPGRADE_REQUIRED`, `SKILL_CONFLICT`, `AGENT_UPDATE_CONFLICT`, `UPLOAD_RESULT_UNKNOWN` |
| 2 | Usage error | `INVALID_ARGUMENT`, `UNKNOWN_COMMAND`, `SKILL_NOT_FOUND` |
| 3 | Configuration error | `AUTH_TOKEN_MISSING`, `BASE_URL_MISSING`, `UNSUPPORTED_BASE_URL`, `PROJECT_SCOPE_MISMATCH`, `PROJECT_SCOPE_UNVERIFIED` |
| 4 | Remote API error | `API_ERROR`, `GRANT_REVOKED`, `SCOPE_MISMATCH`, `NOT_PROJECT_MEMBER`, `TEAM_ORGANIZATION_NOT_SUPPORTED`, `LOGIN_NOT_AVAILABLE` |
| 5 | Network error (retryable) | `NETWORK_ERROR` |
| 6 | Version mismatch | `VERSION_MISMATCH` (`skills print --strict`) |


## License

[Apache-2.0](LICENSE)
