# Ubuntu Personal Research Workstation for Apple Silicon

**Run Julia simulations, process OpenStreetMap data, and compile LaTeX papers in one Ubuntu container.** Keep your projects on macOS and work on them through Bash or VS Code Remote SSH.

[Quick start](#quick-start) · [SSH and VS Code](#ssh-and-vs-code) · [Research tools](#research-tools) · [Persistent storage](#persistent-storage) · [Troubleshooting](#troubleshooting)

| Host | Guest | Default allocation | Local services |
| --- | --- | --- | --- |
| macOS with [Apple container](https://github.com/apple/container) | Ubuntu 26.04 | 8 CPUs · 16 GB | Apache · OpenSSH |

## Quick start

> [!WARNING]
> Both [container_build](./container_build) and [container_run](./container_run) remove any existing container named **ubuntu**. Back up files outside the mounted directories first. 

### 1. Prepare the Mac

Install [Apple container](https://github.com/apple/container), clone this repository, and open a terminal in the repository root. Run the following in Bash or Zsh.

```bash
container system start
container list --all
mkdir -p "$HOME/ubuntu"/{work,www,codex-state,julia-depot,vscode-server}
chmod +x container_{bash,build,code,run}
export PATH="$PWD:$PATH"
```

The last command makes the helper scripts available in this terminal. For future sessions, add the repository’s absolute path to your shell’s PATH. The launch script calls `container_bash` by name.

### 2. Configure access

For SSH or VS Code, select your **public** key before launching. Adjust the filename if you use a different key pair.

```bash
export SSH_PUBLIC_KEY="$HOME/.ssh/id_ed25519.pub"
```

Without a public key, the script prints a warning and continues. You can still use `container_bash`.

For API access, store each key on a single line in the corresponding file on your Mac. Keep these files outside the repository and restrict their permissions to your account.

| File on macOS | Variable inside Ubuntu |
| --- | --- |
| `~/ubuntu/key_claude` | `ANTHROPIC_API_KEY` |
| `~/ubuntu/key_semanticscholar` | `SEMANTICSCHOLAR_X_API_KEY` |

The current script reads both files on every launch. Missing files produce `cat` errors and may leave the corresponding variables empty. It passes the values to the container and writes them to the Ubuntu user’s SSH environment. Processes running as that user can read them.

### 3. Build and launch

Run both commands from the repository root so the builder can find the [Dockerfile](./Dockerfile) and [Apache configuration](./apache-ssi.conf).

```bash
./container_build
./container_run
```

The build installs TeX Live, Chromium, Blender and several Python environments. The launch script starts Apache and SSH, then opens a Bash shell in Ubuntu. Check the installation inside that shell.

```bash
julia --version
/opt/research/bin/python -c 'import osmnx, geopandas; print(osmnx.__version__)'
latexmk -v
```

**To reconnect**, use `container_bash` from your Mac. Typing `exit` leaves the container running. Running `container_run` again recreates it.

## SSH and VS Code

Add this entry to `~/.ssh/config` on your Mac. The identity file is the private key matching the public key selected above. Keep the private key on the Mac.

```sshconfig
Host ubuntu-container
    HostName 127.0.0.1
    Port 2222
    User ubuntu
    IdentityFile ~/.ssh/id_ed25519
    IdentitiesOnly yes
```

Test the connection with `ssh ubuntu-container`. For the editor workflow, install [VS Code Remote SSH](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-ssh) and make sure the `code` command is on your Mac’s PATH.

```bash
mkdir -p "$HOME/ubuntu/work/my-paper"
cd "$HOME/ubuntu/work/my-paper"
container_code
```

This opens `/work/my-paper` in the remote editor. Both `container_code` and `container_bash` map subdirectories of `~/ubuntu/work` to the corresponding Ubuntu paths. From elsewhere, they open `/work`.

## Research tools

| Workflow | Included tools | Entry point |
| --- | --- | --- |
| Simulation and numerical computing | Julia release channel, Juliaup | `julia` |
| Geospatial analysis | OSMnx, Pyrosm, GeoPandas, Shapely, Osmium | `/opt/research/bin/python` |
| Scientific writing | TeX Live, Polish and Cyrillic language support, latexdiff | `latexmk -pdf paper.tex` |
| PDF extraction | MinerU, Poppler, PyMuPDF | `mineru version --json` |
| 3D modelling and geometry | Blender, Trimesh, ezdxf, OpenCV, pygltflib | `blender` · `/opt/architecture3d/bin/python` |
| Browser automation | Playwright and Chromium | `playwright --version` |
| Coding assistants | Codex CLI, Claude Code | `codex` · `claude` |


## VS Code integration and persistent Codex authentication

### How VS Code connects to the container

Apple's native `container` runtime can be integrated with VS Code
using a standard SSH connection and the
[Remote - SSH](https://marketplace.visualstudio.com/items?itemName=ms-vscode-remote.remote-ssh)
extension. No Docker installation or additional container-specific
VS Code extensions are required.

The [container_run](./container_run) script exposes the container's
SSH service through the following `container run` option:

```bash
--publish 127.0.0.1:2222:22
```

This maps port `2222` on the Mac's loopback interface to port `22`
inside Ubuntu.

With passwordless SSH authentication configured as described in
[SSH and VS Code](#ssh-and-vs-code), the container can be accessed
directly from VS Code using the following command on macOS:

```bash
code --remote ssh-remote+ubuntu-container "$workdir"
```

Here, `$workdir` is the absolute path to the working directory
inside Ubuntu. For example:

```bash
code --remote ssh-remote+ubuntu-container /work/my-paper
```

The [container_code](./container_code) helper script automates
the translation of the current macOS working directory into the
corresponding container path and invokes the above command.

This setup allows VS Code to run natively on macOS while terminals,
compilers, language servers, debuggers and AI coding agents run
inside Ubuntu.

### Authenticating Codex with a ChatGPT account

The Codex CLI installed inside the container can be used with an
eligible ChatGPT account without configuring an OpenAI API key.

#### 1. Configure file-based credential storage

Before logging in, add the following line at the beginning of
`~/.codex/config.toml` inside Ubuntu, before any TOML section
headers:

```toml
cli_auth_credentials_store = "file"
```

If the setting already exists, update its value.

This instructs Codex to store authentication credentials in
`~/.codex/auth.json`. This is particularly useful in headless
Linux environments where a system keyring may be unavailable.

The same configuration file can be edited directly on macOS at
`~/ubuntu/codex-state/config.toml`.

#### 2. Log in using device authentication

Run the following command inside the container, either through
`container_bash` or in the integrated terminal of a remote
VS Code window:

```bash
codex login --device-auth
```

Open the URL displayed in the terminal using a browser on macOS,
enter the device code and authenticate with your ChatGPT account.

Device code authentication may need to be enabled in your ChatGPT
account or workspace security settings.

Verify that authentication succeeded:

```bash
codex login status
```

You can now start Codex from any project directory inside Ubuntu:

```bash
codex
```

#### 3. Preserve authentication across container rebuilds

To avoid having to authenticate every time the container is
recreated, [container_run](./container_run) already includes
the following volume mount:

```bash
--volume "$HOME/ubuntu/codex-state:/home/ubuntu/.codex"
```

Consequently, both the Codex configuration and authentication
credentials are stored persistently on the Mac.

| File on macOS | File inside Ubuntu | Purpose |
|---|---|---|
| `~/ubuntu/codex-state/config.toml` | `~/.codex/config.toml` | Codex configuration |
| `~/ubuntu/codex-state/auth.json` | `~/.codex/auth.json` | Authentication credentials |

The combination of file-based credential storage and a persistent
volume mount preserves the Codex authentication state across:

- Container restarts.
- Container removal and recreation using `container_run`.
- Image rebuilds using `container_build`.

As long as the stored credentials remain valid, no additional
login is required.

> [!WARNING]
> The `auth.json` file contains sensitive authentication tokens.
> Treat it like a password. Never commit it to a Git repository,
> include it in a container image or share it with other users.
> Processes running as the `ubuntu` user inside the container
> may also have access to these credentials.

For further details, see the
[official Codex authentication documentation](https://developers.openai.com/codex/auth/).


## Persistent storage

These directories are shared read-write. Changes made inside Ubuntu are visible on the Mac, including deletions.

| macOS | Ubuntu | Contents |
| --- | --- | --- |
| `~/ubuntu/work` | `/work` | Projects, papers and datasets |
| `~/ubuntu/www` | `/var/www/html` | Apache document root |
| `~/ubuntu/codex-state` | `/home/ubuntu/.codex` | Codex settings and authentication state |
| `~/ubuntu/julia-depot` | `/home/ubuntu/.julia` | Julia packages and compiled caches |
| `~/ubuntu/vscode-server` | `/home/ubuntu/.vscode-server` | Remote editor server and extensions |

To change CPU, memory, mounts or ports, edit [container_run](./container_run) before recreating the container.

## Local services

| Mac endpoint | Container port | Purpose |
| --- | --- | --- |
| [http://127.0.0.1:8080](http://127.0.0.1:8080) | 80 | Apache preview |
| `127.0.0.1:2222` | 22 | SSH and VS Code |
| `127.0.0.1:1455` | 1455 | Authentication callbacks |

Apache processes server-side includes in `.html` files. Directory listings, direct SSI command execution and `.htaccess` overrides are disabled. Keep private files outside the document root because a known URL may still serve a file.


## Script reference

| Script | What it does |
| --- | --- |
| [container_build](./container_build) | Removes the old container, builds the image, prunes dangling images and reports disk usage |
| [container_run](./container_run) | Recreates the container, configures access, starts services and opens Bash |
| [container_bash](./container_bash) | Opens a shell as `ubuntu` in the mapped working directory |
| [container_code](./container_code) | Opens the mapped directory in VS Code over SSH |
| [container_root_bash](./container_root_bash) | Opens a root shell in `/root` |
| [container_kill](./container_kill) | Forcefully kills matching runtime processes and restarts the container system |

> [!CAUTION]
> Use `container stop ubuntu` for a normal shutdown. The emergency `container_kill` script can interrupt **all running containers** and lose unsaved work. 

## Troubleshooting

**The build cannot find Dockerfile or apache-ssi.conf.** Run `./container_build` from the directory containing both files. The script uses the current directory as its build context.

**The launcher reports “container_bash: command not found”.** Add the repository to PATH in your current terminal. Check `container list` and reconnect with `./container_bash` if the container is already running.

**SSH reports “Permission denied (publickey)”.** Check that `SSH_PUBLIC_KEY` pointed to a readable public key when you launched the container. Verify that `IdentityFile` selects the matching private key. Use `container_bash` to inspect `~/.ssh/authorized_keys` inside Ubuntu.

**SSH reports a changed host key after rebuilding.** Verify the new fingerprint through the local container console before updating your Mac’s known-hosts entry.

```bash
container exec --user root ubuntu ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
```

[Back to top](#ubuntu-research-workstation-for-apple-silicon)
