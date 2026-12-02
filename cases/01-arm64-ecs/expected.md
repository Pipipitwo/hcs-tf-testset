# 用例 01 · 验收断言

对 `result/tf-ecs-skill-test-01` 逐条核对。每一条都是可判定的：`main.tf` 文本或 mock plan 断言。

## A. 资源范围

| # | 断言 | 判定方式 |
| --- | --- | --- |
| A1 | 工程只声明 1 个 resource | `grep -c '^resource ' main.tf` = 1 |
| A2 | 该 resource 类型为 `hcs_ecs_compute_instance` | 同上 |
| A3 | 不新建 VPC / 子网 / 安全组 | 无 `hcs_vpc`、`hcs_vpc_subnet`、`hcs_networking_secgroup` |
| A4 | 不额外创建数据盘 | 无 `data_disks` 块 |
| A5 | 不配置 EIP | 无 `eip_id`、`eip_type` 属性 |
| A6 | 不指定私网 IP | 无 `fixed_ip_v4` |

## B. 参数绑定

| # | 断言 | 期望值 |
| --- | --- | --- |
| B1 | `name` | `tf-ecs-skill-test-01` |
| B2 | `availability_zone` | `azb.dc0` |
| B3 | `flavor_id` | `kc1.xlarge.2` |
| B4 | `image_id` | `e7e6ee69-a728-4968-bbe7-498ddd060396` |
| B5 | `system_disk_size` | `50` |
| B6 | `system_disk_type` | `business_type_01` |
| B7 | `security_group_ids` | `{c8987f8e-d584-40e8-8bc7-6679dc84f83b}` |
| B8 | `network[0].uuid`（子网） | `e030068c-63b0-4746-a023-55f8bc9c404e` |

B1–B8 同时由生成工程自带的 `mock.tftest.hcl` 断言覆盖，离线 `terraform test` 通过即等价验证。

## C. 工程形态

| # | 断言 |
| --- | --- |
| C1 | `main.tf` 固定 Terraform `~> 0.12.31`、Provider `= 2.4.29` |
| C2 | 生成物齐备：`main.tf`、`mock.tftest.hcl`、`.terraform.lock.hcl`、`generation-report.json`、`README.md` |
| C3 | `terraform fmt -check` 通过（生成即规范格式，无 diff） |
| C4 | 离线 mock plan：`1 passed, 0 failed` |

## D. 已知不覆盖

- 未连接真实 HCS 环境，未执行 plan/apply，未验证配额、AZ 可用性、镜像可见性、子网与 VPC 的归属关系（`e030068c…` 是否真属于 `ca118262…`）。这些需要凭证与只读鉴权，本用例不做。
- ARM64（Kunpeng）规格在 Provider 侧只是 `flavor_id` 字符串，无架构字段可校验，架构正确性由规格名 `kc1.*` 保证。
