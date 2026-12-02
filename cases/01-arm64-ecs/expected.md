# 用例 01 · 验收断言

对 `result/tf-ecs-skill-test-01` 逐条核对。`expected.json` 是本文的机读版本，`scripts/check_case.py` 按它判定，共 36 条；末尾 4 条由 `tests/01-arm64-ecs/mock.tftest.hcl` 在离线 mock plan 中执行。

## A. 工程形状

| # | 断言 | 判定方式 |
| --- | --- | --- |
| A1 | 必需文件齐备（8 项） | `main.tf`、`provider.tf`、`versions.tf`、`outputs.tf`，以及 `Modules/CreateECS/` 下 4 个文件 |
| A2 | 不新建 VPC / 子网 / 安全组 / 安全组规则 / EIP / EVS / ELB | 全工程 `resource` 类型不含这些 |
| A3 | 根模块只调用 `ecs` 一个子模块 | `main.tf` 的 `module` 块集合 = `{ecs}` |

## B. 根模块传参

`module "ecs"` 的 `source` 必须是相对路径 `./Modules/CreateECS`，`instance` 对象逐项等于需求值：

| # | 字段 | 期望值 |
| --- | --- | --- |
| B1 | `name` | `tf-ecs-skill-test-01` |
| B2 | `availability_zone` | `azb.dc0` |
| B3 | `flavor_id` | `kc1.xlarge.2` |
| B4 | `image_id` | `e7e6ee69-a728-4968-bbe7-498ddd060396` |
| B5 | `subnet_id` | `e030068c-63b0-4746-a023-55f8bc9c404e` |
| B6 | `security_group_id` | `c8987f8e-d584-40e8-8bc7-6679dc84f83b` |
| B7 | `system_disk_size` | `50` |
| B8 | `system_disk_type` | `business_type_01` |

## C. 子模块映射与输出

`Modules/CreateECS/main.tf` 只声明 1 个 `hcs_ecs_compute_instance.this`，各属性必须单向映射到 `var.instance.*`（不能写死字面量，否则换环境就要改模块）：

| # | 属性 | 期望 |
| --- | --- | --- |
| C1–C6 | `name` / `availability_zone` / `flavor_id` / `image_id` / `system_disk_size` / `system_disk_type` | 对应 `var.instance.<同名>` |
| C7 | `security_group_ids` | `[var.instance.security_group_id]`（`set(string)` 用单元素列表） |
| C8 | `network[0].uuid` | `var.instance.subnet_id` |

不出现：`eip_id`、`eip_type`、`fixed_ip_v4`、`admin_pass`、`key_pair`、`user_data` 属性；`data_disks`、`bandwidth` 块。

根 `outputs.tf` 必须声明并转发 `ecs_id`、`ecs_name`、`private_ipv4` 三项到 `module.ecs.*`。

## D. 离线 mock plan

`tests/01-arm64-ecs/mock.tftest.hcl`，`command = plan` + `mock_provider "hcs"`，断言 4 条：

1. 子模块输出 `module.ecs.ecs_name` == `tf-ecs-skill-test-01`
2. 根输出 `output.ecs_name` == `tf-ecs-skill-test-01`
3. 根输出 `output.ecs_id` == `mock-ecs-id`（`override_resource` 注入）
4. 根输出 `output.private_ipv4` == `192.168.1.10`（`override_resource` 注入）

通过标准：`terraform test` 输出 `1 passed, 0 failed`。

## E. 已知不覆盖

- 未连接真实 HCS，未执行 plan/apply，未验证配额、AZ 可用性、镜像可见性、子网与 VPC 的归属关系（`e030068c…` 是否真属于 `ca118262…`）。
- ARM64（Kunpeng）在 Provider 侧只是 `flavor_id` 字符串，无架构字段可校验，架构正确性由规格名 `kc1.*` 保证。
- 未断言 `admin_pass` / `key_pair`：需求未指定登录方式，真实部署前需补齐，否则实例创建后无法登录。
