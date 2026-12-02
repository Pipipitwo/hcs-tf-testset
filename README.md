# HCS Terraform 测试集

针对 HCS Terraform Skill 的回归测试集。每个用例由三部分组成：

1. **原始需求** —— 客户给的自然语言要求，原样保存，不改写；
2. **生成结果** —— Skill 产出的模块化 Terraform 工程，保留在 `result/`；
3. **可判定的验证** —— 静态断言 + `terraform validate` + `mock_provider` 的 plan 测试，结论写入 `reports/`。

不连接真实 HCS，不执行 `apply`，不保存任何凭证。

## 目录

| 路径 | 内容 |
| --- | --- |
| `cases/<编号>-<场景>/` | `requirement.md` 原始需求、`expected.md` 人读断言、`expected.json` 机读断言 |
| `result/<工程名>/` | Skill 生成的工程（根模块 + `Modules/` 子模块） |
| `tests/<编号>-<场景>/` | 该用例的 `mock.tftest.hcl`，验证时挂进工程临时副本，不污染生成结果 |
| `reports/<编号>-<场景>/` | 验证结论：`summary.json`（机读汇总）与 `structure.txt`（36 条断言逐条结果）。`fmt/init/validate/test` 的原始日志由脚本本地生成、不入库 |
| `scripts/` | `check_case.py` 结构断言、`verify-case.sh` 一键验证 |
| `hcs-iac-runnable/` | 原始 POC 工程（根模块 + 8 个子模块，全量建 VPC/子网/安全组/ECS/EVS/EIP/ELB/NAT/ACL），作对照基线 |

## 用例

| 编号 | 场景 | 生成工程 | 验证 |
| --- | --- | --- | --- |
| 01 | ARM64 单 ECS，引用已有 VPC/子网/安全组 | `result/tf-ecs-skill-test-01` | 结构 36/36、`validate` valid、mock plan 1/1 → `reports/01-arm64-ecs` |

## 用例 01：ARM64 单 ECS

需求原文见 [cases/01-arm64-ecs/requirement.md](cases/01-arm64-ecs/requirement.md)。要点：

- 1 台 ARM64（Kunpeng）ECS，规格 `kc1.xlarge.2`，镜像 `e7e6ee69-a728-4968-bbe7-498ddd060396`
- 可用区 `azb.dc0`，系统盘 50 GB `business_type_01`
- VPC / 子网 / 安全组均为**已有资源**，只给 ID，不在工程内创建
- 不要数据盘、不要 EIP、私网 IP 平台分配

### 生成结构

```
tf-ecs-skill-test-01/
├── main.tf                     # 调用 Modules/CreateECS，传入 instance 对象
├── provider.tf                 # Provider 认证 + 对应变量
├── outputs.tf                  # 转发 ecs_id / ecs_name / private_ipv4
├── versions.tf                 # Provider 版本约束
└── Modules/CreateECS/
    ├── main.tf                 # 唯一的 hcs_ecs_compute_instance
    ├── variables.tf            # instance 对象类型
    ├── outputs.tf              # 子模块输出
    └── versions.tf
```

根模块只做一件事——把需求参数塞进子模块：

```hcl
module "ecs" {
  source = "./Modules/CreateECS"
  instance = {
    name              = "tf-ecs-skill-test-01"
    availability_zone = "azb.dc0"
    flavor_id         = "kc1.xlarge.2"
    image_id          = "e7e6ee69-a728-4968-bbe7-498ddd060396"
    subnet_id         = "e030068c-63b0-4746-a023-55f8bc9c404e"
    security_group_id = "c8987f8e-d584-40e8-8bc7-6679dc84f83b"
    system_disk_size  = 50
    system_disk_type  = "business_type_01"
  }
}
```

子模块把 `instance` 的每一项映射到资源属性，集合层级也对上了（`security_group_ids` 是 `set(string)`，这里用单元素列表包一层）：

```hcl
resource "hcs_ecs_compute_instance" "this" {
  name               = var.instance.name
  availability_zone  = var.instance.availability_zone
  flavor_id          = var.instance.flavor_id
  image_id           = var.instance.image_id
  system_disk_size   = var.instance.system_disk_size
  system_disk_type   = var.instance.system_disk_type
  security_group_ids = [var.instance.security_group_id]
  network {
    uuid = var.instance.subnet_id
  }
}
```

### 验收断言

见 [cases/01-arm64-ecs/expected.md](cases/01-arm64-ecs/expected.md)，`expected.json` 是它的机读版本，`check_case.py` 按它逐条判定，共 36 条：

- `A1` 必需文件齐备（8 项）
- `A2` 未重复创建 VPC / 子网 / 安全组 / EIP / EVS / ELB
- `A3` 根模块只调用 `ecs` 一个子模块
- `B:*` 根模块传给子模块的 8 个参数逐个等于需求值
- `C:*` 子模块 7 个属性 + `network` 块正确映射 `var.instance.*`；6 个不该出现的属性、2 个不该出现的块确认缺失
- `C:output.*` 3 个根输出正确转发 `module.ecs.*`

### 与原始 POC 的差异

| 维度 | `hcs-iac-runnable`（POC） | 本用例生成结果 |
| --- | --- | --- |
| 资源范围 | VPC、子网、安全组、ECS、EVS、EIP、ELB、NAT、ACL 全量创建 | 只建 ECS，网络侧按 ID 复用 |
| 模块划分 | 8 个子模块，每个资源一类 | 1 个子模块 `CreateECS`，只装本次要的资源 |
| 多实例 | `for_each` 遍历 `ecs_instances` map | 单个 `module` 块 + `instance` 对象 |
| 输入形态 | `terraform.tfvars` + 名称到 ID 的 locals 解析 | 已确认的字面量直传 |
| 测试 | 无 | `tests/01-arm64-ecs/mock.tftest.hcl`，4 条断言 |

差异是需求范围不同导致的，不是能力缺口：POC 面向"从零建一整套"，本用例面向"只加一台机器"。

## 复现

前置：Terraform ≥ 1.7（含 `terraform test`）与 HCS Provider 2.4.29。

```sh
# 一键验证：结构断言 + fmt + init + validate + test
HCS_PROVIDER_DIR=/path/to/terraform-provider-hcs_v2.4.29 \
  scripts/verify-case.sh 01-arm64-ecs

# 只跑静态断言
python3 scripts/check_case.py cases/01-arm64-ecs
```

`verify-case.sh` 会把工程复制到临时目录后再动，原因见下面的"重写"一节；`result/` 里的文件不会被改。

## 对生成结果做过的修正

生成结果按原样保存，只动了三处，且都是"不改就跑不起来"或"Skill 自身规则要求"的：

| # | 修正 | 原因 |
| --- | --- | --- |
| 1 | `provider.tf` 的 `default = True` → `true` | HCL 没有 `True` 字面量，会被当成变量引用，`terraform validate` 直接报 `Variables may not be used here`。原始产物无法解析。 |
| 2 | 补 `Modules/CreateECS/outputs.tf` 与根 `outputs.tf`（`ecs_id` / `ecs_name` / `private_ipv4`） | Skill 部署规则要求"子模块暴露必要结果、根模块转发给客户"，原产物缺失，导致没有可断言的对外契约。 |
| 3 | 删除 `.terraform/` 与 `.DS_Store` | Provider 缓存和 macOS 垃圾文件，不属于源码。 |

## Provider 来源与验证环境

`result/` 里的 `versions.tf` 与子模块 `versions.tf` 用 `source = "local/huaweicloud/hcs"`——这是生成环境的**既定约定**，靠本地 filesystem mirror 解析，仓库产物保持原样、不做改动。

`verify-case.sh` 只在**显式传入 `HCS_PROVIDER_DIR`**（即自己搭官方源镜像）时，才在临时副本里把它改写为 `huaweicloud/hcs`；如果本机已有解析 `local/huaweicloud/hcs` 的 mirror，直接设好 `TF_CLI_CONFIG_FILE` 即可，脚本不会碰任何 `source`。

验证环境：

| 项 | 值 |
| --- | --- |
| 主机 | macOS 27.0 / arm64 |
| Terraform | 1.17.1 darwin_arm64 |
| HCS Provider | 2.4.29 darwin_arm64 |
| 结果 | 结构 36/36、`fmt` 通过、`validate` valid、`terraform test` 1 passed 0 failed |

## 给 Skill 的待改进项

验证过程中暴露的问题，记录在此以便回改 Skill：

1. `default = True` 大小写错误——生成的 HCL 无法解析，属于必须修的硬缺陷。
2. `insecure` 默认 `true`，即默认跳过服务端 TLS 校验；与"HCL 默认校验 TLS"的规则相反，应改默认为 `false`，需要跳过时显式开启并写风险说明。
3. 缺少根 `variables.tf`，认证变量直接写在 `provider.tf` 里，与模块结构规范不一致。
4. 未设 `admin_pass` / `key_pair`，真实部署后无法登录；需求未要求登录方式时应在 README 或注释里显式提示。

## 边界

- 不连接真实 HCS：不验证配额、AZ 可用性、镜像可见性，也不验证 `e030068c…` 是否真属于 `ca118262…`。
- ARM64 在 Provider 侧只是规格名字符串，无架构字段可断言；架构正确性由 `kc1.*` 规格保证。
- 需求中的 VPC ID `ca118262…` 在 `hcs_ecs_compute_instance` 上没有对应字段，实例只绑定子网（`network.uuid`），VPC 由子网归属决定。这是 Provider Schema 的约束，不是遗漏。
- `hcs-iac-runnable/` 为原样归档的 POC，仅删除 `.terraform/` 缓存与 `.DS_Store`；其 `terraform.tfvars` 的凭证字段为空。
