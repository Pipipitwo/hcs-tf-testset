# HCS Terraform 测试集

针对 [hcs-tf](https://github.com/suglow/hcs-tf)（HCS Terraform Skill）的回归测试集：每个用例由一份**客户原始需求**驱动，用 Skill 生成 Terraform 工程，再用**可判定的断言**离线验证生成结果。

仓库不存放凭证，不执行 `apply`，所有验证都是本地 `mock_provider` + `command = plan`。

## 目录

| 路径 | 内容 |
| --- | --- |
| `cases/<编号>-<场景>/` | 用例输入：`requirement.md`（原始需求，不改写）、`spec.json`（提交给 Skill 的 spec v1）、`expected.md` / `expected.json`（验收断言） |
| `result/<工程名>/` | Skill 生成结果，原样保存：`main.tf`、`mock.tftest.hcl`、`.terraform.lock.hcl`、`generation-report.json`、`README.md` |
| `reports/<用例>/` | 验证证据：结构断言、`fmt`/`init`/`validate`/`test` 原始输出、`summary.json` |
| `scripts/` | `check_case.py` 结构断言、`verify-case.sh` 一键验证、`adapt_project.py` 部署声明适配 |
| `hcs-iac-runnable/` | 原始 POC 代码（他人交付的整套可运行工程，含 VPC/子网/安全组/ECS/EVS/EIP/ELB/NAT/ACL 模块），作为对照基线 |

## 用例

| 编号 | 场景 | 生成工程 | 验证 |
| --- | --- | --- | --- |
| 01 | ARM64 单 ECS，引用已有 VPC/子网/安全组 | `result/tf-ecs-skill-test-01` | 结构 20/20、`validate` 通过、mock plan 1/1 → `reports/01-arm64-ecs` |

## 用例 01：ARM64 单 ECS

需求原文见 [cases/01-arm64-ecs/requirement.md](cases/01-arm64-ecs/requirement.md)。要点：

- 1 台 ARM64（Kunpeng）ECS，规格 `kc1.xlarge.2`，镜像 `e7e6ee69-a728-4968-bbe7-498ddd060396`
- 可用区 `azb.dc0`，系统盘 50 GB `business_type_01`
- VPC / 子网 / 安全组均为**已有资源**，只给 ID，不在工程内创建
- 不要数据盘、不要 EIP、私网 IP 平台分配

生成结果是**单个资源**，与需求的最小范围一致：

```hcl
resource "hcs_ecs_compute_instance" "ecs" {
  availability_zone  = "azb.dc0"
  flavor_id          = "kc1.xlarge.2"
  image_id           = "e7e6ee69-a728-4968-bbe7-498ddd060396"
  name               = "tf-ecs-skill-test-01"
  security_group_ids = ["c8987f8e-d584-40e8-8bc7-6679dc84f83b"]
  system_disk_size   = 50
  system_disk_type   = "business_type_01"
  network {
    uuid = "e030068c-63b0-4746-a023-55f8bc9c404e"
  }
}
```

验收断言逐条见 [cases/01-arm64-ecs/expected.md](cases/01-arm64-ecs/expected.md)，`expected.json` 是它的机器可读版本。

### 与原始 POC 的差异

| 维度 | `hcs-iac-runnable`（POC） | 本用例生成结果 |
| --- | --- | --- |
| 组织方式 | 根模块 + 8 个子模块（`Modules/Create*`），`for_each` 处理 map 列表 | 单文件单资源（需求只有一个资源，不引入模块层） |
| 资源范围 | VPC、子网、安全组、ECS、EVS、EIP、ELB、NAT、ACL 全量创建 | 只建 ECS，网络侧按 ID 复用 |
| 输入形态 | `terraform.tfvars` + 名称到 ID 的 locals 解析 | 全部为已确认的字面量 |
| 测试 | 无 | 生成 `mock.tftest.hcl`，覆盖 8 条参数断言 |

差异是需求范围不同导致的，不是能力缺口：POC 面向"从零建一整套"，本用例面向"只加一台机器"。

## 复现

前置条件：Terraform ≥ 1.7（含 `terraform test`）与 HCS Provider 2.4.29；用 Skill 重新生成时需要 `hcs-tf`（官方包只提供 Windows/Linux AMD64）。

### 1. 生成

```sh
# 用官方包（Windows AMD64 / Linux AMD64）
<skill-root>/bin/<platform>/hcs-tf generate \
  --spec cases/01-arm64-ecs/spec.json \
  --out result/tf-ecs-skill-test-01 --json
```

`generate` 输出 `resource_count = 1`、`reference_count = 0`。输出目录必须不存在。

### 2. 验证

```sh
# HCS_PROVIDER_DIR 指向解包后的 terraform-provider-hcs_v2.4.29 目录
HCS_PROVIDER_DIR=/path/to/terraform-provider-hcs_v2.4.29 \
  scripts/verify-case.sh 01-arm64-ecs
```

脚本做四件事：对照 `expected.json` 校验 `main.tf` 结构与参数、`fmt -check`、`init -backend=false`、`validate -json`、`test -json`，日志写入 `reports/<用例>/`，退出码即结论。

也可以只跑结构断言：

```sh
python3 scripts/check_case.py cases/01-arm64-ecs
```

## 本机验证记录与偏差

用例 01 的验证在下列环境完成：

| 项 | 值 |
| --- | --- |
| 主机 | macOS 27.0 / arm64 |
| Terraform | 1.17.1 darwin_arm64 |
| HCS Provider | 2.4.29 darwin_arm64 |
| 结果 | 结构 20/20、`fmt` 通过、`validate` valid、`terraform test` 1 passed 0 failed |

偏差说明（重要，不影响代码正确性，但影响复现方式）：

1. **官方 `hcs-tf` 无法在 macOS 上直接执行**。包内只带 `windows_amd64` / `linux_amd64` 运行时，且 `validate` 内部硬校验平台。因此本机是用仓库源码 `go build` 出的 darwin 版本执行 `generate`；`validate` 则由 `scripts/verify-case.sh` 复刻同一套阶段（`fmt` → `init -backend=false` → `validate` → `test`）完成。
2. **`.terraform.lock.hcl` 只在 Linux/Windows 平台可用**。锁文件里的哈希对应包内的 Linux/Windows Provider ZIP，macOS 上 `init -lockfile=readonly` 会报校验和不匹配，所以本地验证会在临时副本里重新生成锁文件；仓库里保存的锁文件保持 Skill 原始产物不动。
3. 本地验证把 `required_version` 从部署用的 `~> 0.12.31` 放宽，并把 Provider 声明改成 Terraform 1.x 的 `source = "huaweicloud/hcs"` 写法——这与官方 `validate` 的 `prepareProject` 做的是同一件事，资源段落一个字节都不改。

要拿到官方格式的 `validation-report.json`，在 Windows 或 Linux AMD64 上执行：

```sh
<skill-root>/bin/<platform>/hcs-tf validate --project result/tf-ecs-skill-test-01 --out runs --json
```

期望 `status=passed`、`stage=test`、`expected=1`、`passed=1`。

## 边界

- 不连接真实 HCS：不验证配额、AZ 可用性、镜像可见性，也不验证 `e030068c…` 是否真属于 `ca118262…`。这些需要凭证与只读鉴权。
- ARM64 在 Provider 侧只是规格名字符串，无架构字段可断言；架构正确性由 `kc1.*` 规格保证。
- 需求中的 VPC ID `ca118262…` 在 `hcs_ecs_compute_instance` 上没有对应字段，实例只绑定子网（`network.uuid`），VPC 由子网归属决定。这是 Provider Schema 的约束，不是遗漏。
- 生成结果未设置 `admin_pass` / `key_pair`，需求未要求登录方式。真实部署前需要补齐，否则实例创建后无法登录。
- `hcs-iac-runnable/` 为原样归档的 POC，仅删除了 `.terraform/` 缓存与 `.DS_Store`；其 `terraform.tfvars` 中凭证字段为空。
