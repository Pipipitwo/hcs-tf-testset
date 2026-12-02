#!/usr/bin/env python3
"""对照 cases/<case>/expected.json 校验 result/<project> 的模块化 Terraform 工程。

覆盖四类断言：
  A1 必需文件齐备
  A2 未出现应被复用的资源类型（不重复创建 VPC/子网/安全组/EIP…）
  A3 根模块只调用期望的子模块，没有多余模块
  B  根模块传给子模块的参数逐项等于需求值
  C  子模块资源属性正确映射到 module 输入；根 outputs 正确转发

只解析本类工程用到的 HCL 子集（块 / 属性 / 字符串 / 数字 / 布尔 / 列表 / 对象 /
var.x.y 表达式），不追求通用 HCL 支持。

用法:
    python3 scripts/check_case.py cases/01-arm64-ecs [--project result/tf-ecs-skill-test-01] [--json]
"""

from __future__ import annotations

import json
import os
import re
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
IDENT_CHARS = set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-.")


class HclError(Exception):
    pass


# ---------------------------------------------------------------- 词法


def tokenize(text: str):
    tokens, i, n = [], 0, len(text)
    while i < n:
        ch = text[i]
        if ch in " \t\r\n":
            i += 1
            continue
        if ch == "#" or (ch == "/" and i + 1 < n and text[i + 1] == "/"):
            while i < n and text[i] != "\n":
                i += 1
            continue
        if ch == '"':
            j, buf = i + 1, []
            while j < n:
                if text[j] == "\\":
                    buf.append(text[j:j + 2])
                    j += 2
                    continue
                if text[j] == '"':
                    break
                buf.append(text[j])
                j += 1
            if j >= n:
                raise HclError("字符串未闭合")
            tokens.append(("STRING", "".join(buf)))
            i = j + 1
            continue
        if ch in "{}[]=,()":
            tokens.append((ch, ch))
            i += 1
            continue
        j = i
        while j < n and text[j] in IDENT_CHARS:
            j += 1
        if j == i:
            raise HclError(f"无法识别的字符 {ch!r}")
        tokens.append(("IDENT", text[i:j]))
        i = j
    return tokens


# ---------------------------------------------------------------- 语法


def parse_value(tokens, i):
    if i >= len(tokens):
        raise HclError("值表达式不完整")
    kind, value = tokens[i]
    if kind == "STRING":
        return value, i + 1
    if kind == "IDENT" and i + 1 < len(tokens) and tokens[i + 1][0] == "(":
        depth, j, parts = 0, i + 1, [value]
        while j < len(tokens):
            if tokens[j][0] == "(":
                depth += 1
            elif tokens[j][0] == ")":
                depth -= 1
                if depth == 0:
                    j += 1
                    break
            parts.append(str(tokens[j][1]))
            j += 1
        return {"expr": "".join(parts)}, j
    if kind == "IDENT":
        if value == "true":
            return True, i + 1
        if value == "false":
            return False, i + 1
        try:
            return int(value), i + 1
        except ValueError:
            pass
        try:
            return float(value), i + 1
        except ValueError:
            return {"expr": value}, i + 1
    if kind == "[":
        items, i = [], i + 1
        while i < len(tokens) and tokens[i][0] != "]":
            if tokens[i][0] == ",":
                i += 1
                continue
            item, i = parse_value(tokens, i)
            items.append(item)
        if i >= len(tokens):
            raise HclError("列表未闭合")
        return items, i + 1
    if kind == "{":
        obj, i = {}, i + 1
        while i < len(tokens) and tokens[i][0] != "}":
            if tokens[i][0] == ",":
                i += 1
                continue
            if tokens[i][0] != "IDENT":
                raise HclError(f"对象键非法: {tokens[i]}")
            key = tokens[i][1]
            i += 1
            if i >= len(tokens) or tokens[i][0] != "=":
                raise HclError(f"对象键 {key} 后缺少 =")
            obj[key], i = parse_value(tokens, i + 1)
        if i >= len(tokens):
            raise HclError("对象未闭合")
        return obj, i + 1
    raise HclError(f"无法解析的值: {tokens[i]}")


def parse_body(tokens, i, top=False):
    node = {"attrs": {}, "blocks": []}
    while i < len(tokens) and tokens[i][0] != "}":
        kind, head = tokens[i]
        if kind != "IDENT":
            raise HclError(f"语句必须以标识符开头，实际是 {tokens[i]}")
        i += 1
        labels = []
        while i < len(tokens) and tokens[i][0] == "STRING":
            labels.append(tokens[i][1])
            i += 1
        if i >= len(tokens):
            raise HclError(f"{head} 语句不完整")
        if tokens[i][0] == "=":
            value, i = parse_value(tokens, i + 1)
            node["attrs"][head] = value
        elif tokens[i][0] == "{":
            body, i = parse_body(tokens, i + 1)
            node["blocks"].append({"type": head, "labels": labels, "body": body})
        else:
            raise HclError(f"{head} 后既不是 = 也不是 {{")
    if i >= len(tokens):
        if top:
            return node, i
        raise HclError("块未闭合")
    return node, i + 1


def parse_file(path: str):
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    tokens = tokenize(text)
    node, index = parse_body(tokens, 0, top=True)
    if index != len(tokens):
        raise HclError(f"{path}: 解析后仍有剩余内容")
    return node


def blocks(node, block_type):
    return [item for item in node["blocks"] if item["type"] == block_type]


def resources(node):
    found = {}
    for item in blocks(node, "resource"):
        if len(item["labels"]) != 2:
            raise HclError(f"resource 标签非法: {item['labels']}")
        found[f"{item['labels'][0]}.{item['labels'][1]}"] = item["body"]
    return found


def walk_tf_files(project: str):
    for base, _dirs, files in os.walk(project):
        if ".terraform" in base:
            continue
        for name in sorted(files):
            if name.endswith(".tf"):
                yield os.path.join(base, name)


# ---------------------------------------------------------------- 断言


class Checker:
    def __init__(self):
        self.rows = []

    def check(self, ok, ident, detail):
        self.rows.append({"id": ident, "ok": bool(ok), "detail": detail})
        return ok

    @property
    def failed(self):
        return [row for row in self.rows if not row["ok"]]


def compare_label(value):
    if isinstance(value, dict) and set(value) == {"expr"}:
        return f"${{{value['expr']}}}"
    if isinstance(value, list):
        return "[" + ", ".join(compare_label(v) for v in value) + "]"
    if isinstance(value, dict):
        return "{" + ", ".join(f"{k}={compare_label(v)}" for k, v in sorted(value.items())) + "}"
    return repr(value)


def run(case_dir, project_dir):
    with open(os.path.join(case_dir, "expected.json"), encoding="utf-8") as handle:
        spec = json.load(handle)

    checker = Checker()

    # A1 必需文件
    for rel in spec.get("required_files", []):
        path = os.path.join(project_dir, rel)
        checker.check(os.path.isfile(path), "A1", f"存在 {rel}")

    parsed = {}
    for path in walk_tf_files(project_dir):
        try:
            parsed[os.path.relpath(path, project_dir)] = parse_file(path)
        except HclError as exc:
            checker.check(False, "parse", f"{os.path.relpath(path, project_dir)}: {exc}")
            return checker

    # A2 禁止出现的资源类型
    seen_types = set()
    for node in parsed.values():
        seen_types.update(key.split(".")[0] for key in resources(node))
    hit = sorted(seen_types & set(spec.get("forbidden_resource_types", [])))
    checker.check(not hit, "A2", "未重复创建应复用的资源" if not hit
                  else f"出现不该创建的资源: {', '.join(hit)}")

    # A3 根模块只调用期望的模块
    root_main = parsed.get("main.tf")
    if root_main is None:
        checker.check(False, "A3", "缺少 main.tf")
        return checker
    modules = {item["labels"][0]: item["body"] for item in blocks(root_main, "module") if item["labels"]}
    expect_modules = spec.get("root_modules", {})
    extra = sorted(set(modules) - set(expect_modules))
    missing = sorted(set(expect_modules) - set(modules))
    checker.check(not extra and not missing, "A3",
                  f"根模块调用: {sorted(modules)}，与期望一致" if not extra and not missing
                  else f"模块不一致: 多余={extra} 缺失={missing}")

    # B 根模块传参
    for name, want in expect_modules.items():
        body = modules.get(name)
        if body is None:
            continue
        source = body["attrs"].get("source")
        checker.check(source == want.get("source"), f"B:{name}.source",
                      f"module.{name}.source = {source!r} (期望 {want.get('source')!r})")
        for arg, expected in want.get("arguments", {}).items():
            actual = body["attrs"].get(arg, "<<缺失>>")
            checker.check(compare_label(actual) == compare_label(expected), f"B:{name}.{arg}",
                          f"module.{name}.{arg} = {compare_label(actual)} (期望 {compare_label(expected)})")

    # C 子模块资源映射与输出转发
    for subdir, want in spec.get("submodules", {}).items():
        sub_path = os.path.join(project_dir, subdir, "main.tf")
        if not os.path.isfile(sub_path):
            checker.check(False, "C", f"缺少 {subdir}/main.tf")
            continue
        sub_resources = resources(parse_file(sub_path))
        for address, resource_want in want.get("resources", {}).items():
            body = sub_resources.get(address)
            if not checker.check(body is not None, f"C:{address}", f"{subdir} 声明了 {address}"):
                continue
            for attr, expected in resource_want.get("attributes", {}).items():
                actual = body["attrs"].get(attr, "<<缺失>>")
                checker.check(compare_label(actual) == compare_label(expected), f"C:{address}.{attr}",
                              f"{attr} = {compare_label(actual)} (期望 {compare_label(expected)})")
            for attr in resource_want.get("absent_attributes", []):
                checker.check(attr not in body["attrs"], f"C:{address}!{attr}", f"未设置 {attr}")
            for block, entries in resource_want.get("blocks", {}).items():
                actual_blocks = blocks(body, block)
                ok = checker.check(len(actual_blocks) == len(entries), f"C:{address}.{block}",
                                   f"{block} 块数量 {len(actual_blocks)} (期望 {len(entries)})")
                if not ok:
                    continue
                for index, entry in enumerate(entries):
                    for attr, expected in entry.items():
                        actual = actual_blocks[index]["body"]["attrs"].get(attr, "<<缺失>>")
                        checker.check(compare_label(actual) == compare_label(expected),
                                      f"C:{address}.{block}[{index}].{attr}",
                                      f"{block}[{index}].{attr} = {compare_label(actual)} (期望 {compare_label(expected)})")
            for block in resource_want.get("absent_blocks", []):
                checker.check(not blocks(body, block), f"C:{address}!{block}", f"未声明 {block} 块")

    root_outputs = parsed.get("outputs.tf")
    want_outputs = spec.get("outputs", [])
    if want_outputs:
        if root_outputs is None:
            checker.check(False, "C:outputs", "缺少 outputs.tf")
        else:
            declared = {item["labels"][0]: item["body"] for item in blocks(root_outputs, "output") if item["labels"]}
            for name in want_outputs:
                body = declared.get(name)
                if not checker.check(body is not None, f"C:output.{name}", f"声明 output {name}"):
                    continue
                expected = {"expr": f"module.ecs.{name}"}
                actual = body["attrs"].get("value", "<<缺失>>")
                checker.check(compare_label(actual) == compare_label(expected), f"C:output.{name}.value",
                              f"output.{name} 转发 module.ecs.{name}（实际 {compare_label(actual)}）")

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
        with open(os.path.join(case_dir, "expected.json"), encoding="utf-8") as handle:
            project_dir = os.path.join(REPO, "result", json.load(handle)["project"])

    try:
        checker = run(case_dir, project_dir)
    except HclError as exc:
        print(f"FAIL  解析失败: {exc}")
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
