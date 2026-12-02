#!/usr/bin/env python3
"""对照 cases/<case>/expected.json 校验 result/<project>/main.tf 的结构与参数绑定。

只解析本仓库生成的扁平 main.tf（resource 顶层 + 一层嵌套块），不追求通用 HCL 支持。

用法:
    python3 scripts/check_case.py cases/01-arm64-ecs [--project result/tf-ecs-skill-test-01]
    python3 scripts/check_case.py cases/01-arm64-ecs --json
"""

from __future__ import annotations

import json
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


class HclError(Exception):
    pass


def _unquote(value: str):
    value = value.strip()
    if value.startswith("[") and value.endswith("]"):
        inner = value[1:-1].strip()
        if not inner:
            return []
        return [_unquote(item) for item in _split_list(inner)]
    if value.startswith('"') and value.endswith('"'):
        return value[1:-1]
    if value in ("true", "false"):
        return value == "true"
    try:
        return int(value)
    except ValueError:
        pass
    try:
        return float(value)
    except ValueError:
        return value


def _split_list(inner: str):
    items, depth, current, quoted = [], 0, [], False
    for ch in inner:
        if ch == '"':
            quoted = not quoted
        if not quoted:
            if ch in "[{(":
                depth += 1
            elif ch in "]})":
                depth -= 1
            elif ch == "," and depth == 0:
                items.append("".join(current))
                current = []
                continue
        current.append(ch)
    if "".join(current).strip():
        items.append("".join(current))
    return items


def parse_main(path: str):
    """返回 [{"type":..., "name":..., "attrs": {...}, "blocks": {name: [ {...} ]}}]"""
    try:
        text = open(path, encoding="utf-8").read()
    except OSError as exc:
        raise HclError(f"无法读取 {path}: {exc}")

    resources = []
    stack = []  # 每层: {"kind":"resource"|"block", "attrs":{},"blocks":{},"name":str}
    ignored = 0  # 顶层 terraform/provider/variable 等块的跳过深度

    for raw in text.splitlines():
        line = raw.split("#", 1)[0].rstrip()
        if not line.strip():
            continue
        stripped = line.strip()

        if ignored:
            ignored += stripped.count("{") - stripped.count("}")
            continue

        match = re.match(r'resource\s+"([^"]+)"\s+"([^"]+)"\s*\{', stripped)
        if match:
            entry = {"kind": "resource", "type": match.group(1), "name": match.group(2),
                     "attrs": {}, "blocks": {}}
            resources.append(entry)
            stack.append(entry)
            continue

        match = re.match(r'([A-Za-z_][\w-]*)\s*\{', stripped)
        if match:
            if not stack:
                if match.group(1) in ("terraform", "provider", "variable", "locals", "output"):
                    ignored = 1
                    continue
                raise HclError(f"块 {match.group(1)} 出现在 resource 之外，且不在忽略列表")
            block = {"kind": "block", "name": match.group(1), "attrs": {}, "blocks": {}}
            stack[-1]["blocks"].setdefault(match.group(1), []).append(block)
            stack.append(block)
            continue

        if stripped == "}":
            if not stack:
                raise HclError("多余的 }")
            stack.pop()
            continue

        match = re.match(r'([A-Za-z_][\w-]*)\s*=\s*(.+)$', stripped)
        if match:
            if not stack:
                continue
            stack[-1]["attrs"][match.group(1)] = _unquote(match.group(2))
            continue

        raise HclError(f"无法解析的行: {stripped}")

    if stack:
        raise HclError("花括号未闭合")
    return resources


def normalize(value):
    if isinstance(value, list):
        return sorted(json.dumps(normalize(v), sort_keys=True) for v in value)
    return value


class Checker:
    def __init__(self):
        self.rows = []

    def check(self, ok: bool, ident: str, detail: str):
        self.rows.append({"id": ident, "ok": bool(ok), "detail": detail})
        return ok

    @property
    def failed(self):
        return [row for row in self.rows if not row["ok"]]


def run(case_dir: str, project_dir: str) -> Checker:
    spec_path = os.path.join(case_dir, "expected.json")
    with open(spec_path, encoding="utf-8") as handle:
        spec = json.load(handle)

    main_path = os.path.join(project_dir, "main.tf")
    resources = parse_main(main_path)
    by_type = {}
    for resource in resources:
        by_type.setdefault(resource["type"], []).append(resource)

    checker = Checker()

    forbidden = spec.get("forbidden_resource_types", [])
    present_forbidden = [name for name in forbidden if name in by_type]
    checker.check(not present_forbidden, "A3", "未出现应被复用的资源类型" if not present_forbidden
                  else f"出现了不该创建的资源: {', '.join(present_forbidden)}")

    expected_types = set(spec["resources"])
    extra = sorted(set(by_type) - expected_types)
    checker.check(not extra, "A1", f"只声明期望的资源类型: {sorted(expected_types)}" if not extra
                  else f"出现多余资源类型: {', '.join(extra)}")

    for rtype, want in spec["resources"].items():
        found = by_type.get(rtype, [])
        count_ok = checker.check(len(found) == want.get("count", 1), "A1",
                                 f"{rtype} 数量 {len(found)} (期望 {want.get('count', 1)})")
        if not count_ok or not found:
            continue
        resource = found[0]

        for attr, value in want.get("attributes", {}).items():
            actual = resource["attrs"].get(attr, "<<缺失>>")
            ok = actual != "<<缺失>>" and normalize(actual) == normalize(value)
            checker.check(ok, f"B:{attr}", f"{attr} = {actual!r} (期望 {value!r})")

        for attr in want.get("absent_attributes", []):
            checker.check(attr not in resource["attrs"], f"A:{attr}", f"未设置 {attr}")

        for block, entries in want.get("blocks", {}).items():
            actual_blocks = resource["blocks"].get(block, [])
            ok = len(actual_blocks) == len(entries)
            checker.check(ok, f"B:{block}", f"{block} 块数量 {len(actual_blocks)} (期望 {len(entries)})")
            if not ok:
                continue
            for index, entry in enumerate(entries):
                for attr, value in entry.items():
                    actual = actual_blocks[index]["attrs"].get(attr, "<<缺失>>")
                    checker.check(normalize(actual) == normalize(value), f"B:{block}[{index}].{attr}",
                                  f"{block}[{index}].{attr} = {actual!r} (期望 {value!r})")

        for block in want.get("absent_blocks", []):
            checker.check(block not in resource["blocks"], f"A:{block}", f"未声明 {block} 块")

    return checker


def main(argv):
    as_json = "--json" in argv
    argv = [item for item in argv if item != "--json"]
    if not argv:
        print(__doc__)
        return 2

    case_dir = argv[0]
    project_dir = None
    if "--project" in argv:
        project_dir = argv[argv.index("--project") + 1]
    if project_dir is None:
        name = json.load(open(os.path.join(case_dir, "expected.json"), encoding="utf-8"))["project"]
        project_dir = os.path.join(REPO, "result", name)

    try:
        checker = run(case_dir, project_dir)
    except HclError as exc:
        print(f"FAIL  解析 main.tf 失败: {exc}")
        return 1

    if as_json:
        print(json.dumps({"project": project_dir, "checks": checker.rows,
                          "failed": len(checker.failed)}, ensure_ascii=False, indent=2))
    else:
        for row in checker.rows:
            print(f"{'PASS' if row['ok'] else 'FAIL'}  [{row['id']}] {row['detail']}")
        total = len(checker.rows)
        print(f"\n{total - len(checker.failed)}/{total} 通过")
    return 0 if not checker.failed else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
