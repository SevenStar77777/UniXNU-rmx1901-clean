# v203 Windows 快照核对记录

- 核对日期：2026-12-25
- 位置：Windows 本机 `E:\v203`（设备 LAPTOP-8AS7GDTQ）
- 校正说明：此前只检查云主机 `/home/user`，错误地写成“没有 v203 快照”。本地 Windows 上实际存在完整 v203 二进制构建产物；本文件记录实测哈希与构成，撤销该错误结论。

## 1. 文件与 SHA-256

| 文件 | 大小（B） | SHA-256 | 说明 |
| --- | ---: | --- | --- |
| `v203-avb.img` | 67,108,864 | `aeb734180958c5e607b6d65372c5c698035cfd0fe324ba35c82df8537c49e6d3` | AVB 签名后的 boot 镜像 |
| `v203-raw.img` | 64,376,832 | `57cbf55118df09a008956d0d4124db81496a0fdfb1396dc085b689deb96a607a` | 未签名 raw 镜像 |
| `kernel.macho` | 51,249,152 | `d3e07b7d85e6c841538030d3b4739d739c41812e2cf94fbdb164528e44acd541` | v203 内核 |
| `kernel.macho.adt` | 14,048 | `1f74e6af106e01de913e68bf9fe0104ae3cd03720e0c63975a3a98df1bff9278` | ADT；与 v316/v317 记录中的 ADT 哈希相同 |
| `data-seed.dbr` | 73,840 | `3760403d5f9d85e50af2d8c66a654b9c758369c4cc0044e1433c3bfdcb74f3fa` | Data seed |
| `toml-new.txt`、`toml-check.txt` | 402 | `25fad82f0977e2147571c81c381d998af48eea666bfc625dad220f67d4884423` | 启动配置，两文件哈希相同 |
| `build203.ps1` | 3,602 | `ef206fbd243ed57cefee0aa32564433b8b94b8d8d50de8f05077e6099433430b` | 组装脚本 |

## 2. 启动配置（`toml-new.txt`）

```toml
args = "-v native-ufs-root=1 cpus=1 data-persist=2"
```

对应 APPLE 菜单项：`default = "xnu"`，payload `Payloads/kernel.macho`，initrd `Payloads/seed.img`。

## 3. 构成方式（`build203.ps1` 记录）

- 以 `E:\v202\v202-raw.img` 为底（v202 kernel SHA-256 `886efa6efa238002e8b1985a5eb79f661db163a0732584ba061832c03e95af8c`，raw SHA-256 `961c2545c62e43a0b15e3d275606e3b4c673261968f870274cf089f9240b7c17`）。
- 截取 FAT 窗口 offset `5,656,576`、长度 `58,720,256`，用 `patch-fatfile.js` 分别替换：
  - `UNIXNU~1.TOM` → `toml-new.txt`
  - `KERNEL~1.MAC` → `kernel.macho`
- 脚本回读校验 `kern-check.bin`、`adt-check.bin`、`toml-check.txt`、`seed-check.bin`，四者哈希均与源文件一致后写回 FAT。
- 最后由 `D:\unixnu-build\sign-boot.ps1` 以 `stock-boot.img` 模板做 AVB 签名。

## 4. 与 v202 的差异

- 内核大小同为 51,249,152 B；v203 相对 v202 只替换了内核体，ADT、seed、TOML 与 v202 相同。
- 对两个内核做只读字符串比对，v203 新增的诊断字符串为：
  `==V203 persist: state=%lu gpt=0x%lx pages=%lu first_lba=%lu writes=%lu err=%lu`
- 说明 v203 属于 v190–v233 自建 store 取证期的 persist 诊断构建；不是无自研痕迹的源码基线。

## 5. 证据边界

- 这里确认的是**二进制产物存在且哈希可查**。没有找到 v203 对应的源码树、git commit、tag 或内核编译日志，不能按当前 UniXNU 源码直接重建同源内核。
- 没有从该快照或本仓找到 v203 真机启动到某一阶段的新屏幕记录；不得把“存在 v203 镜像”写成“v203 已真机验证通过”。
- 可用途：作为参数/镜像 A/B 对照物、追溯旧实验的物证；不能替代官方 format-2 设备仓的源码基线。
