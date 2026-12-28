#!/bin/bash
# Read-only project check. Prints facts for review and never changes the project.
set -uo pipefail
# Write ${var} before Chinese text: the macOS system bash 3.2 reads those bytes as part of the name.
cd "${1:-.}" || exit 2
root="$(pwd -P)"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || { echo "不是 Git 仓库：$root" >&2; exit 2; }

ok() { echo "[通过] $*"; }
bad() { echo "[问题] $*"; }
info() { echo "[信息] $*"; }
# Without this Git escapes and quotes non-ASCII paths, so suffix patterns silently miss them.
git() { command git -c core.quotepath=false "$@"; }
# Files that are tracked, or new and not ignored.
files="$(git ls-files --cached --others --exclude-standard)"
has() { grep -qE "$1" <<<"$files"; }
list() { head -5 | sed 's/^/         /'; }

echo "== $(basename "$root")"
[[ -z "$(git status --porcelain)" ]] || info "有 $(git status --porcelain | wc -l | tr -d ' ') 处未提交的改动"

echo "-- 命令"
makefile="$(grep -iE '^(gnu)?makefile$' <<<"$files" | head -1)"
if [[ -n "$makefile" ]]; then
  # A target may share its line with others, such as "lint test: ".
  targets="$(grep -E '^[A-Za-z][^=]*:([^=]|$)' "$makefile" | cut -d: -f1 | tr ' ' '\n')"
  for name in lint test package clean; do
    if grep -qx -- "$name" <<<"$targets"; then ok "make $name"; else bad "Makefile 缺少 $name"; fi
  done
  # Without arguments make runs the first target. It should explain, not build.
  first="$(sed -nE 's/^\.DEFAULT_GOAL *[:?]?= *([^ #]+).*/\1/p' "$makefile" | tail -1)"
  [[ -n "$first" ]] || first="$(head -1 <<<"$targets")"
  if [[ "$first" == help ]]; then ok "make 会列出命令"; else bad "直接执行 make 会运行 ${first}，而不是列出命令"; fi
else
  bad "没有 Makefile"
fi

echo "-- 格式化"
if has '\.swift$'; then
  if has '(^|/)\.swift-?format$'; then ok "Swift 格式化配置"; else bad "有 Swift 代码，没有 .swiftformat 或 .swift-format"; fi
fi
if has '\.(ts|tsx|jsx|mjs|js)$' && has '(^|/)package\.json$'; then
  if has '(^|/)(\.prettierrc.*|prettier\.config\..*|biome\.jsonc?|\.oxfmtrc.*|dprint\.json)$' ||
    git grep -qE --untracked '"(prettier|@biomejs/biome|oxfmt|dprint)"' -- ':(glob)**/package.json' 2>/dev/null; then
    ok "JS/TS 格式化工具"
  else
    bad "有 JS/TS 代码，没有格式化工具"
  fi
fi
while IFS= read -r manifest; do
  [[ -n "$manifest" ]] && grep -q '^\[package\]' "$manifest" || continue
  command -v cargo >/dev/null || { info "没有安装 cargo，未检查 Rust 格式"; break; }
  # -l prints only the names of files that differ. Nothing is written.
  if unformatted="$(cargo fmt --manifest-path "$manifest" --check -- -l 2>/dev/null)"; then
    ok "Rust 格式 $manifest"
  elif [[ -n "$unformatted" ]]; then
    bad "$manifest 有 $(sort -u <<<"$unformatted" | wc -l | tr -d ' ') 个 Rust 文件格式不一致"
  else
    info "$manifest 无法检查 Rust 格式，需手动运行 cargo fmt --check"
  fi
done < <(grep -E '(^|/)Cargo\.toml$' <<<"$files")
if has '\.py$' && has '(^|/)pyproject\.toml$' && ! has '(^|/)\.?ruff\.toml$' && ! git grep -qE --untracked 'ruff|black' -- ':(glob)**/pyproject.toml' 2>/dev/null; then bad "Python 没有格式化工具"; fi

echo "-- 目录"
for dir in .build dist; do
  if git check-ignore -q "$dir/x"; then ok "已忽略 $dir/"; else bad ".gitignore 没有忽略 $dir/"; fi
done
tracked="$(git ls-files | grep -E '(^|/)(\.build|dist|target|node_modules|DerivedData|xcuserdata)/|(^|/)\.DS_Store$')"
if [[ -n "$tracked" ]]; then bad "提交了构建产物或本机文件："; list <<<"$tracked"; fi
for dir in target src-tauri/target build DerivedData out release; do
  if [[ -d "$dir" ]] && git check-ignore -q "$dir"; then bad "中间产物不在 .build/：${dir}（$(du -sh "$dir" 2>/dev/null | cut -f1 | tr -d ' ')）"; fi
done
tauri_frontend_dist=""
while IFS= read -r tauri_conf; do
  [[ -f "$tauri_conf" ]] || continue
  frontend_dist="$(sed -nE 's/.*"frontendDist"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/p' "$tauri_conf" | head -1)"
  if [[ "$frontend_dist" == "../dist" || "$frontend_dist" == "dist" ]]; then
    tauri_frontend_dist="$tauri_conf"
    bad "Tauri 前端输出配置为 dist/，建议改为 .build/web（配置：${tauri_frontend_dist}）"
    break
  fi
done < <(grep -E '(^|/)tauri[^/]*\.conf\.json$' <<<"$files")
if [[ -d dist ]]; then
  release_files='\.(zip|dmg|pkg|exe|msi|tar\.gz|tgz|whl|rpm|AppImage|deb)$'
  strange="$(find dist -mindepth 1 -maxdepth 1 | grep -vE "$release_files|/SHA256SUMS[^/]*\$|\.sha256\$|/\.DS_Store\$")"
  if [[ -n "$strange" ]]; then
    if [[ -z "$tauri_frontend_dist" ]]; then
      bad "dist/ 中有非发布文件："
    fi
    list <<<"$strange"
  fi
  packages="$(find dist -maxdepth 1 -type f | grep -E "$release_files")"
  if [[ -n "$packages" ]]; then
    unnamed="$(grep -vE '[0-9]+\.[0-9]+' <<<"$packages")"
    if [[ -n "$unnamed" ]]; then bad "发布文件名没有版本号："; list <<<"$unnamed"; fi
    [[ -n "$(find dist -maxdepth 1 \( -name 'SHA256SUMS*' -o -name '*.sha256' \))" ]] || bad "dist/ 没有校验和"
  fi
else
  info "没有 dist/，还没打过包"
fi

echo "-- 版本与锁文件"
while IFS= read -r manifest; do
  manifest_dir="$(dirname "$manifest")"
  dir="$(dirname "$manifest")"
  case "$(basename "$manifest")" in
    Cargo.toml) locks="Cargo.lock" ;;
    package.json) locks="package-lock.json pnpm-lock.yaml yarn.lock bun.lock bun.lockb" ;;
    pyproject.toml) locks="uv.lock poetry.lock" ;;
    *) locks="" ;;
  esac
  found=""
  # A workspace member uses the lock file of the nearest parent that has one.
  while :; do
    for lock in $locks; do
      if [[ -n "$(git ls-files -- "$dir/$lock")" ]]; then found="${dir#./}/$lock"; found="${found#./}"; break 2; fi
    done
    [[ "$dir" != . ]] || break
    dir="$(dirname "$dir")"
  done
  if [[ -n "$found" ]]; then
    ok "锁文件 $found"
  else
    bad "$manifest 没有提交锁文件"
    check_dir="$manifest_dir"
    while :; do
      ignored=""
      for lock in $locks; do
        if git check-ignore -q "$check_dir/$lock"; then ignored="$check_dir/$lock"; break; fi
      done
      if [[ -n "$ignored" ]]; then
        bad "$ignored 被 .gitignore 忽略，无法提交锁文件"
        break
      fi
      [[ "$check_dir" != . ]] || break
      check_dir="$(dirname "$check_dir")"
    done
  fi
done < <(grep -E '(^|/)(Cargo\.toml|package\.json|pyproject\.toml)$' <<<"$files")
json_version() { sed -nE 's/^[[:space:]]*"version": *"([0-9][^"]*)".*/\1/p' "$1" 2>/dev/null | head -1; }
toml_version() { awk '/^\[/ { p = ($0 ~ /^\[(package|workspace\.package|project)\]/) } p && /^version *= *"/ { gsub(/^[^"]*"|".*$/, ""); print; exit }' "$1" 2>/dev/null; }
read_version() { case "$1" in *.toml) toml_version "$1" ;; *) json_version "$1" ;; esac; }
xcode_version() { sed -nE 's/.*MARKETING_VERSION *[:=] *"?([0-9][0-9.]*)"?.*/\1/p' "$1" | sort -u; }
# A crate with "version.workspace = true" takes its version from the nearest workspace root.
version_file() {
  local dir="$1"
  if grep -qE '^version(\.workspace *=| *= *\{ *workspace *=) *true' "$dir/Cargo.toml" 2>/dev/null; then
    while [[ "$dir" != . ]]; do
      dir="$(dirname "$dir")"
      if grep -q '^\[workspace\.package\]' "$dir/Cargo.toml" 2>/dev/null; then break; fi
    done
  fi
  echo "$dir/Cargo.toml"
}
versions=""
seen=""
while IFS= read -r conf; do
  [[ -n "$conf" ]] || continue
  dir="$(dirname "$conf")"
  places=""
  count=0
  for file in "$(version_file "$dir")" "$conf" "$(dirname "$dir")/package.json"; do
    [[ -f "$file" ]] || continue
    value="$(read_version "$file")"
    if [[ -n "$value" ]]; then places+="${file#./} ${value}；"; count=$((count + 1)); versions+="$value"$'\n'; seen+="${file#./}"$'\n'; fi
  done
  if [[ "$count" -gt 1 ]]; then
    bad "版本号写在多处：${places%；}"
  elif [[ "$count" == 1 ]]; then
    ok "版本来源唯一：${places%；}"
  else
    bad "没有读到 Tauri 的版本号，需核实：$conf"
  fi
done < <(grep -E '(^|/)tauri\.conf\.json$' <<<"$files")
# Packages in one repository may be released separately, so several versions are a fact to review, not a problem.
sources=""
while IFS= read -r manifest; do
  [[ -f "$manifest" ]] && ! grep -qxF -- "$manifest" <<<"$seen" || continue
  # XcodeGen's project.pbxproj is generated from project.yml. Treat the YAML
  # as the manual version source and leave the generated file for consistency checks.
  if [[ "$(basename "$manifest")" == project.pbxproj ]] &&
    { [[ -f "$(dirname "$manifest")/project.yml" ]] || [[ -f "$(dirname "$manifest")/project.yaml" ]] ||
      [[ -f "$(dirname "$(dirname "$manifest")")/project.yml" ]] ||
      [[ -f "$(dirname "$(dirname "$manifest")")/project.yaml" ]]; }; then
    project_dir="$(dirname "$manifest")"
    project_yml="$project_dir/project.yml"
    [[ -f "$project_yml" ]] || project_yml="$project_dir/project.yaml"
    [[ -f "$project_yml" ]] || project_yml="$(dirname "$project_dir")/project.yml"
    [[ -f "$project_yml" ]] || project_yml="$(dirname "$project_dir")/project.yaml"
    generated_version="$(xcode_version "$manifest")"
    source_version="$(xcode_version "$project_yml")"
    if [[ -n "$generated_version" && -n "$source_version" && "$generated_version" != "$source_version" ]]; then
      bad "XcodeGen 版本不一致：$project_yml ${source_version}；$manifest ${generated_version}"
    fi
    continue
  fi
  case "$manifest" in
    *.pbxproj | *.yml | *.yaml) values="$(xcode_version "$manifest")" ;;
    *) values="$(read_version "$manifest")" ;;
  esac
  while IFS= read -r value; do
    if [[ -n "$value" ]]; then sources+="$manifest $value"$'\n'; versions+="$value"$'\n'; fi
  done <<<"$values"
done < <(grep -E '(^|/)(Cargo\.toml|package\.json|pyproject\.toml|project\.(pbxproj|ya?ml))$' <<<"$files")
if [[ -n "$sources" ]]; then
  info "共 $(grep -c . <<<"$sources") 处版本号，最多列 5 处，需核实是否只有一个来源或各自独立发布："; list <<<"${sources%$'\n'}"
elif [[ -z "$versions" ]]; then
  info "没有读到版本号（例如 Go 项目用 Git 标签），需人工核对"
fi
while IFS= read -r value; do
  # Two-part versions such as 1.0 match too many unrelated numbers.
  [[ "$value" == *.*.* ]] || continue
  hard="$(git grep -nE "(^|[^0-9.])${value//./\\.}([^0-9.]|\$)" -- '*.rs' '*.swift' '*.ts' '*.tsx' '*.js' '*.go' '*.py' \
    ':!*[Tt]ests/*' ':!*.test.*' 2>/dev/null | cut -c1-140)"
  if [[ -n "$hard" ]]; then bad "代码里可能写死了版本 ${value}，需核实："; list <<<"$hard"; fi
done < <(sort -u <<<"$versions")

if [[ "$(uname)" == Darwin ]]; then
  echo "-- 重复 App 与签名"
  apps="$(find . -name node_modules -prune -o -type d -name '.?*' -prune -o -type d -name '*.app' -print -prune 2>/dev/null)"
  if [[ -n "$apps" ]]; then bad "普通目录里有 App，Spotlight 会搜到："; list <<<"$apps"; fi
  lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
  # Xcode builds outside the project by default, so also match by bundle ID and app name.
  configs="$(grep -E '(^|/)(project\.pbxproj|project\.ya?ml|tauri[^/]*\.conf\.json|Cargo\.toml)$|\.xcconfig$' <<<"$files")"
  values() { while IFS= read -r config; do [[ ! -f "$config" ]] || sed -nE "$1" "$config"; done <<<"$configs" | grep -v '[$]' | sort -u; }
  ids="$(values 's/.*(PRODUCT_BUNDLE_IDENTIFIER|"?identifier"?) *[:=] *"?([A-Za-z0-9._-]+\.[A-Za-z0-9._-]+)"?[ ;,]*$/\2/p')"
  names="$(values 's/.*(PRODUCT_NAME|"productName") *[:=] *"?([^";]+)"?[ ;,]*$/\2/p'
    sed -nE 's/(.*\/)?([^/]+)\.xcodeproj\/.*/\2/p' <<<"$files" | sort -u)"
  registered="$("$lsregister" -dump 2>/dev/null | ROOT="$root/" IDS="$ids" NAMES="$names" awk '
    BEGIN {
      n = split(ENVIRON["IDS"], a, "\n"); for (i = 1; i <= n; i++) if (a[i] != "") ids[a[i]]
      n = split(ENVIRON["NAMES"], a, "\n"); for (i = 1; i <= n; i++) if (a[i] != "") names[a[i]]
      root = ENVIRON["ROOT"]
    }
    function flush(  base) {
      if (path ~ /\.app$/ && path !~ /^\/(System|Applications)\//) {
        base = path; sub(/.*\//, "", base); sub(/\.app$/, "", base)
        if (index(path, root) == 1 || id in ids || base in names) print path
      }
      path = ""; id = ""
    }
    /^-----/ { flush() }
    /^path:/ { path = $0; sub(/^path: +/, "", path); sub(/ \(0x[0-9a-f]+\)$/, "", path) }
    /^identifier:/ { id = $2 }
    END { flush() }' | sort -u)"
  if has '(^|/)tauri\.conf\.json$' && ! git grep -q --untracked '"signingIdentity"' -- '*tauri*.conf.json'; then
    bad "Tauri 没有设置 signingIdentity，打出的 App 可能签名无效"
  fi
  while IFS= read -r app; do
    [[ -z "$app" ]] || codesign --verify --deep --strict "$app" 2>/dev/null || bad "构建出的 App 签名无效：$app"
  done < <(find .build target src-tauri/target -type d -name '*.app' -prune -print 2>/dev/null)
  while IFS= read -r name; do
    app="/Applications/$name.app"
    # The installed copy may simply predate a fix, so this alone is not a project problem.
    [[ -z "$name" || ! -d "$app" ]] || codesign --verify --deep --strict "$app" 2>/dev/null || info "已安装的 App 签名无效，不影响本机使用：$app"
  done <<<"$names"
  if [[ -n "$registered" ]]; then bad "系统登记了 /Applications 以外的本项目 App 或同名 App，需核实："; list <<<"$registered"; fi
fi

echo "-- GitHub Actions"
flows="$(grep -E '^\.github/workflows/.*\.ya?ml$' <<<"$files")"
[[ -n "$flows" ]] || info "没有 GitHub Actions"
# Line-based checks for block-style YAML. They find common mistakes but cannot prove a workflow is safe.
scan_flow() {
  awk '
    function finish() { if (job != "" && !timeout && !reusable) print "任务 " job " 没有超时" }
    { line = $0; match(line, /^ */); indent = RLENGTH; text = substr(line, indent + 1) }
    text == "" { next }
    # GitHub expands expressions before the shell starts, even inside shell comments.
    in_run && indent > run_indent { check(line); next }
    text ~ /^#/ { next }
    { in_run = 0 }
    indent == 0 { finish(); job = ""; in_jobs = (text ~ /^jobs:/); in_perm = (text ~ /^permissions:/); job_indent = 0
      if (in_perm && text ~ /write/) wide = 1 }
    indent > 0 && in_perm && text ~ /: *["\047]?write/ { wide = 1 }
    in_jobs && indent > 0 {
      if (!job_indent) job_indent = indent
      if (indent == job_indent) { finish(); job = text; sub(/:.*/, "", job); timeout = reusable = key_indent = 0 }
      else {
        if (!key_indent) key_indent = indent
        if (indent == key_indent && text ~ /^timeout-minutes:/) timeout = 1
        # A job that calls a reusable workflow cannot set a timeout.
        if (indent == key_indent && text ~ /^uses:/) reusable = 1
      }
    }
    text ~ /^(- +)?(run|script):/ {
      in_run = 1; run_indent = indent
      if (match(text, /^- +/)) run_indent += RLENGTH
      check(text)
    }
    function check(s) {
      if (s ~ /\$\{\{[^}]*(github\.head_ref|github\.event\.[A-Za-z_.*\[\]0-9]*(title|body|message|label|ref|name|email))/) unsafe = 1
      if (s !~ /^ *#/ && s ~ /(^|[ ;&|(])make +[a-z]/) makes = 1
    }
    END {
      finish()
      if (wide) print "顶层权限可写"
      if (unsafe) print "外部输入直接拼进 run 或 script"
      if (!makes) print "没有调用 make 命令"
    }' "$1"
}
while IFS= read -r flow; do
  [[ -f "$flow" ]] || continue
  issues=""
  grep -qE '^permissions:' "$flow" || issues+="没有默认权限；"
  while IFS= read -r issue; do [[ -z "$issue" ]] || issues+="${issue}；"; done < <(scan_flow "$flow")
  if grep -qE '^[^#]*(ubuntu|macos|windows)-latest' "$flow"; then issues+="runner 用了 latest；"; fi
  if grep -qE '^[^#]*pull_request_target' "$flow"; then issues+="用了 pull_request_target，需核对安全；"; fi
  if grep -qE '^ *permissions: *write-all' "$flow"; then issues+="权限为 write-all；"; fi
  loose="$(grep -E '^[^#]*uses:' "$flow" | grep -cvE 'uses: *\./|@([0-9a-f]{40}|sha256:[0-9a-f]{64})')"
  [[ "$loose" == 0 ]] || issues+="$loose 个 action 没有固定到 SHA；"
  if [[ -n "$issues" ]]; then bad "${flow}：${issues%；}"; else info "${flow}：未发现明显问题，仍需人工核对"; fi
done <<<"$flows"
