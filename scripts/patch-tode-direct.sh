#!/usr/bin/env bash
set -euo pipefail
[[ "${SHELLOS_FULL_REINSTALL:-}" == 1 ]] || { echo "run the complete ShellOS reinstall" >&2; exit 1; }
MODE="${1:-}"
[[ "$MODE" != --check ]] || shift
ROOT="${1:-$HOME/.local/lib/tode}"
NODE=$(command -v node || true)
if [[ -z "$NODE" ]]; then
  for candidate in "$HOME"/.local/share/tode/code-server/*/lib/node; do
    [[ ! -x "$candidate" ]] || { NODE="$candidate"; break; }
  done
fi
"$NODE" - "$ROOT" "$MODE" <<'JS'
const fs = require("node:fs"), path = require("node:path");
const root = process.argv[2], check = process.argv[3] === "--check";
const mark = "/* shellos: direct HTTPS v2 */";
const directOptions = [
  "-a", "-x", "-o", "ForwardAgent=no", "-o", "ClearAllForwardings=yes",
  "-o", "ProxyCommand=none", "-o", "ProxyJump=none",
  "-o", "ControlMaster=no", "-o", "ControlPath=none",
];
const aliasCheck = `
    if (!/^(?:[A-Za-z0-9_][A-Za-z0-9._-]*@)?[A-Za-z0-9][A-Za-z0-9._-]*$/.test(target))
        throw new Error("Use a configured SSH alias, without SSH flags");`;

for (const [name, edits] of [
  ["dist/main.js", [[
    "async function sshCommand(target, args) {",
    'async function sshCommand(target, args) {\n    ' + mark +
      '\n    if (process.platform !== "darwin") fail("Open remote folders from the Mac Kitty client");',
  ]]],
  ["dist/ssh.js", [
    [
      /function sshOpen\(runtime, target, options\) \{[\s\S]*?const child = \(0, node_child_process_1\.spawn\)\(runtime\.bin, argv, \{ stdio: "inherit" \}\);/,
      `function sshOpen(_runtime, target, options) {
    ${mark}${aliasCheck}
    /* shellos: ready-url v1 */
    if (options.readyUrl) throw new Error("Pass the project path to open it over HTTPS.");
    const launcher = node_path_1.default.join(require("node:os").homedir(), ".local", "bin", "tode-remote");
    const argv = [target, options.remotePath ?? "~"];
    if (options.split) argv.push("--split", options.split);
    if (options.size) argv.push("--size", options.size);
    const child = (0, node_child_process_1.spawn)(launcher, argv, { stdio: "inherit" });`,
    ],
    [
      "const { destination, hostArgs } = resolveSshDestination(target);",
      `${mark}${aliasCheck}
    const destination = target;`,
    ],
    [
      'spawnSync)("ssh", [...hostArgs, destination, command]',
      `spawnSync)("/usr/bin/ssh", [...${JSON.stringify(directOptions)}, "--", destination, command]`,
    ],
    [
      'child.on("exit", (code) => resolve(code ?? 0));',
      'child.on("exit", (code) => resolve(code ?? 1));',
    ],
  ]],
  ["vendor/terminal-browser/cli/dist/main.js", [[
    'const target = args.find((arg) => arg.startsWith("--ssh="))?.slice("--ssh=".length);',
    `const target = args.find((arg) => arg.startsWith("--ssh="))?.slice("--ssh=".length);
  ${mark}
  if (target !== undefined) fail("Use tode-remote for a direct HTTPS workspace");`,
  ]]],
]) {
  const file = path.join(root, name);
  let text = fs.readFileSync(file, "utf8");
  for (const [original, updated] of edits) {
    if (text.includes(updated)) continue;
    if (check || text.split(original).length !== 2) throw new Error("Unexpected direct HTTPS anchor: " + name);
    text = text.replace(original, () => updated);
  }
  if (!check) fs.writeFileSync(file, text);
}
JS
"$NODE" --check "$ROOT/dist/ssh.js"
"$NODE" --check "$ROOT/dist/main.js"
"$NODE" --check "$ROOT/vendor/terminal-browser/cli/dist/main.js"
echo "Direct HTTPS guards verified"
