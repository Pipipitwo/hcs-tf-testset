# 用例 01 · ARM64 单 ECS（引用已有网络）

> 这是交给 HCS Terraform Skill 的原始输入，不要改写。改需求请新建用例。

## 一、资源需求

新建一台 ARM64 架构的 ECS，配置参考已有 ECS：

| 项目 | 值 |
| --- | --- |
| ECS 名称 | `tf-ecs-skill-test-01` |
| 可用区 | `azb.dc0` |
| CPU 架构 | ARM64（Hisilicon） |
| 规格 | `kc1.xlarge.2`（4 vCPU、8 GB 内存） |
| 镜像 | `CPCS-ccsp-v2.2.6-Standard-arm` |
| 镜像 ID | `e7e6ee69-a728-4968-bbe7-498ddd060396` |
| 操作系统 | Huawei Cloud EulerOS 2.0 64bit |
| VPC | `vpc-terraform`，ID `ca118262-a9b1-4c54-9e4d-939c3bd16f51` |
| 子网 | `subnet-terraform`，ID `e030068c-63b0-4746-a023-55f8bc9c404e` |
| 安全组 | `default`，ID `c8987f8e-d584-40e8-8bc7-6679dc84f83b` |
| 系统盘 | 50 GB，类型 `business_type_01` |

约束：

- 不额外创建数据盘
- 不配置 EIP
- 私网 IP 由平台自动分配

## 二、输入性质

- VPC / 子网 / 安全组均为**已有资源**，需求直接给出 ID，不在本次工程中创建。
- 镜像、规格、可用区均由客户指定为确定值，无需保留为输入变量。
- 因此本用例期望的最小工程是：**1 个 `hcs_ecs_compute_instance` 资源 + 其 `network` 块**，不含任何网络侧资源。

## 三、验收点

见 [expected.md](expected.md)。
