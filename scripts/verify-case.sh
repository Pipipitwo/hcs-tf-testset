#!/usr/bin/env bash
# 离线验证单个用例：结构断言 + terraform fmt / init / validate / test。
#
# 用法:
#   scripts/verify-case.sh 01-arm64-ecs [工程目录]
#
# 环境变量:
#   TERRAFORM           terraform 可执行文件，默认 terraform（需 >= 1.7，含 terraform test）
#   HCS_PROVIDER_DIR    HCS Provider 2.4.29 解包目录（含 terraform-provider-hcs_v2.4.29）。
#                       未设置时使用当前 TF_CLI_CONFIG_FILE / 插件缓存里的 Provider。
#
# 产物写入 reports/<case>/，退出码即验证结论。

set -euo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
case_name=${1:?用法: scripts/verify-case.sh <case 目录名> [工程目录]}
case_dir="$root/cases/$case_name"
[ -d "$case_dir" ] || { echo "找不到用例目录 $case_dir" >&2; exit 2; }

project=${2:-"$root/result/$(python3 -c 'import json,sys;print(json.load(open(sys.argv[1]))["project"])' "$case_dir/expected.json")"}
[ -d "$project" ] || { echo "找不到工程目录 $project" >&2; exit 2; }

TERRAFORM=${TERRAFORM:-terraform}
out="$root/reports/$case_name"
mkdir -p "$out"

tmp=$(mktemp -d)
cleanup() {
  if [ -n "${mirror_dir:-}" ]; then rm -rf "$mirror_dir"; fi
  rm -rf "$tmp"
}
trap cleanup EXIT

status=0
run_stage() {  # run_stage <名字> <日志文件> <命令...>
  local name=$1 log=$2; shift 2
  if "$@" > "$log" 2>&1; then
    echo "PASS  $name"
  else
    local code=$?
    echo "FAIL  $name (exit $code) — 见 ${log#"$root"/}"
    status=1
  fi
}

# 1. 结构断言：对照 expected.json
echo "== 结构断言 =="
if python3 "$root/scripts/check_case.py" "$case_dir" --project "$project" \
     > "$out/structure.txt" 2>&1; then
  tail -1 "$out/structure.txt"
else
  cat "$out/structure.txt"
  status=1
fi

# 2. 复制工程到临时目录，剔除缓存
cp -R "$project"/. "$tmp"/
rm -rf "$tmp/.terraform" "$tmp/.DS_Store"
find "$tmp" -name '.DS_Store' -delete

# 3. 挂上本用例的 mock 测试
if [ -d "$root/tests/$case_name" ]; then
  cp "$root/tests/$case_name"/*.tftest.hcl "$tmp"/
fi

# 4. 可选：用本地 Provider 目录搭 filesystem mirror
if [ -n "${HCS_PROVIDER_DIR:-}" ]; then
  uname_s=$(uname -s | tr '[:upper:]' '[:lower:]')
  uname_m=$(uname -m)
  case "$uname_m" in
    x86_64|amd64) goarch=amd64 ;;
    arm64|aarch64) goarch=arm64 ;;
    *) echo "不支持的架构 $uname_m" >&2; exit 2 ;;
  esac
  case "$uname_s" in
    darwin) goos=darwin ;;
    linux) goos=linux ;;
    *) echo "不支持的系统 $uname_s" >&2; exit 2 ;;
  esac
  # 工程按生成环境约定使用本地镜像源 local/huaweicloud/hcs。本机若只提供官方源
  # 镜像，则在临时副本里改写为 huaweicloud/hcs；仓库产物保持原样。
  python3 - "$tmp" <<'PY'
import os, sys
root = sys.argv[1]
for base, _dirs, files in os.walk(root):
    for name in files:
        if not name.endswith(".tf"):
            continue
        path = os.path.join(base, name)
        text = open(path, encoding="utf-8").read()
        fixed = text.replace('source  = "local/huaweicloud/hcs"', 'source  = "huaweicloud/hcs"')
        fixed = fixed.replace('source = "local/huaweicloud/hcs"', 'source = "huaweicloud/hcs"')
        if fixed != text:
            open(path, "w", encoding="utf-8").write(fixed)
PY

  platform="${goos}_${goarch}"
  mirror_dir="$tmp/tf-mirror"
  mkdir -p "$mirror_dir/registry.terraform.io/huaweicloud/hcs/2.4.29"
  ln -sfn "$HCS_PROVIDER_DIR" "$mirror_dir/registry.terraform.io/huaweicloud/hcs/2.4.29/$platform"
  cat > "$mirror_dir/terraform.tfrc" <<EOF
provider_installation {
  filesystem_mirror {
    path    = "$mirror_dir"
    include = ["registry.terraform.io/huaweicloud/hcs"]
  }
}
EOF
  export TF_CLI_CONFIG_FILE="$mirror_dir/terraform.tfrc"
fi

export TF_IN_AUTOMATION=1
cd "$tmp"

echo "== Terraform 阶段 =="
"$TERRAFORM" version > "$out/terraform-version.txt" 2>&1 || true
run_stage "fmt -check" "$out/fmt.txt"       "$TERRAFORM" fmt -check -recursive -diff -no-color
run_stage "init"       "$out/init.txt"      "$TERRAFORM" init -backend=false -input=false -no-color
run_stage "validate"   "$out/validate.json" "$TERRAFORM" validate -json
run_stage "test"       "$out/test.jsonl"    "$TERRAFORM" test -json -no-color

# 5. 汇总
python3 - "$out" "$case_name" "$project" <<'PY'
import json, os, re, sys
out, case_name, project = sys.argv[1], sys.argv[2], sys.argv[3]
summary = {"case": case_name, "project": os.path.basename(project.rstrip("/")),
           "status": "passed", "fmt": None, "validate": None, "test": None}

fmt_path = os.path.join(out, "fmt.txt")
if os.path.exists(fmt_path):
    clean = os.path.getsize(fmt_path) == 0
    summary["fmt"] = {"check": "passed" if clean else "diff-pending"}
    if not clean:
        summary["status"] = "failed"

vpath = os.path.join(out, "validate.json")
if os.path.exists(vpath):
    try:
        data = json.load(open(vpath))
        summary["validate"] = {"valid": data.get("valid"), "errors": data.get("error_count")}
    except Exception:
        summary["validate"] = {"valid": None, "errors": None}

tpath = os.path.join(out, "test.jsonl")
passed = failed = 0
if os.path.exists(tpath):
    for line in open(tpath, encoding="utf-8", errors="replace"):
        line = line.strip()
        if not line.startswith("{"):
            continue
        try:
            event = json.loads(line)
        except Exception:
            continue
        if event.get("type") == "test_summary":
            block = event.get("test_summary", {})
            passed = block.get("passed", 0)
            failed = block.get("failed", 0) + block.get("errored", 0)
summary["test"] = {"passed": passed, "failed": failed}

st = os.path.join(out, "structure.txt")
if os.path.exists(st):
    tail = open(st, encoding="utf-8", errors="replace").read().strip().splitlines()[-1]
    match = re.search(r"(\d+)/(\d+)", tail)
    if match:
        summary["structure"] = {"passed": int(match.group(1)), "total": int(match.group(2))}

ver = os.path.join(out, "terraform-version.txt")
if os.path.exists(ver):
    match = re.search(r"Terraform v(\S+)", open(ver, encoding="utf-8", errors="replace").read())
    if match:
        summary["terraform_version"] = match.group(1)

if summary["validate"] and summary["validate"].get("valid") is not True:
    summary["status"] = "failed"
if not summary["test"] or summary["test"]["passed"] == 0 or summary["test"]["failed"]:
    summary["status"] = "failed"

with open(os.path.join(out, "summary.json"), "w", encoding="utf-8") as handle:
    json.dump(summary, handle, ensure_ascii=False, indent=2)
    handle.write("\n")
print(f"validate={summary['validate']} test={summary['test']}")
PY

echo
if [ "$status" -eq 0 ]; then
  echo "结果: PASS —— 日志在 reports/$case_name/"
else
  echo "结果: FAIL —— 日志在 reports/$case_name/" >&2
fi
exit "$status"
