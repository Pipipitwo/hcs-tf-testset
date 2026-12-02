#!/usr/bin/env python3
"""把生成的部署工程适配成本机可离线验证的工程。

等价于 hcs-tf validate 内部的 prepareProject：只替换根目录 main.tf 里的
Terraform 0.12 部署声明块（required_version + 字符串式 required_providers），
换成 Terraform 1.x 可识别的写法，资源本身一个字节都不动。

用法:
    python3 scripts/adapt_project.py <工程目录> [--constraint '= 1.17.1']
"""

from __future__ import annotations

import sys

REPLACEMENT = """terraform {
  required_version = "__CONSTRAINT__"
  required_providers {
    hcs = {
      source  = "huaweicloud/hcs"
      version = "= 2.4.29"
    }
  }
}"""


def find_block(text: str, start: int) -> int:
    depth = 0
    for index in range(start, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return index + 1
    raise ValueError("terraform 块花括号未闭合")


def adapt(path: str, constraint: str) -> bool:
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    if "required_providers" not in text:
        return False
    start = text.find("terraform {")
    if start < 0:
        return False
    end = find_block(text, start)
    block = REPLACEMENT.replace("__CONSTRAINT__", constraint)
    updated = text[:start] + block + text[end:]
    with open(path, "w", encoding="utf-8") as handle:
        handle.write(updated)
    return True


def main(argv):
    if not argv:
        print(__doc__)
        return 2
    constraint = ">= 1.7.0"
    if "--constraint" in argv:
        constraint = argv[argv.index("--constraint") + 1]
    project = argv[0]
    changed = adapt(f"{project}/main.tf", constraint)
    print(f"adapted={changed} constraint={constraint}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
