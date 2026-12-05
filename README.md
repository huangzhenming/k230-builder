# 🚀 k230-builder

Docker build environment for K230 Linux & RTOS SDKs — one image, four toolchains.

---

## 首次安装

### 1. 安装 `k230` 命令

国内用户（推荐）：

```bash
curl -fsSL https://www.kendryte.com/misc/install.sh | bash
```

GitHub（备选）：

```bash
curl -fsSL https://raw.githubusercontent.com/huangzhenming/k230-builder/main/install.sh | bash
```

安装后执行 `source ~/.bashrc` 使 PATH 生效。如需卸载：

```bash
curl -fsSL https://www.kendryte.com/misc/install.sh | bash -s -- --uninstall
```

### 2. 拉取镜像

```bash
k230 pull                      # 拉取最新镜像
```

### 3. 下载工具链

```bash
k230 download-toolchains < linux | rtos | rt-smart | dual | nuttx | llvm | all | TC1..TC8 > [...]
```

download-toolchains 会根据 SDK 类型参数，自动下载相应的编译工具链.
下载完成的工具链存放在 Docker 数据卷 `k230_toolchains` 中，只下载一次，首次启动 ~10GB 磁盘，下载耗时取决于网络。

| 名字 | 工具链 |
|---|---|
| `linux` | 下载 K230 Linux SDK 所需要的工具链 |
| `rtos`、`rt-smart`（同义词） | 下载 K230 RT-Smart SDK 所需要的工具链 |
| `dual` | 下载双系统 SDK（k230_sdk，Linux + RT-Smart）所需要的工具链（TC1 + TC3） |
| `nuttx` | 下载 K230 nuttx SDK 所需要的工具链（TC5） |
| `llvm` | 下载玄铁 LLVM（TC6，仅下载，不进 PATH） |
| `all` |  下载全部工具链（数十 GB， 非必要请勿使用此参数）|
| `TCx` | 手动指定要下载的工具链|

| 编号 | 工具链 | 用途 |
|---|---|---|
| TC1 | Xuantie-900 GCC 5.10.4 (glibc) | RTOS U-Boot / OpenSBI |
| TC2 | Xuantie-900 GCC 6.6.0 (glibc) | Linux SDK |
| TC3 | musl (RT-Smart) | RT-Smart / MPP / CanMV |
| TC4 | RuyiSDK ILP32 (elf) | Linux ILP32 内核 |
| TC5 | xPack riscv-none-elf GCC **14.3.0-1** | NuttX SDK 默认工具链（在 PATH 中） |
| TC6 | 玄铁 LLVM V2.4.0（clang 18.1.8） | 仅下载，供评估 / 热点算子使用 |
| TC7 | xPack riscv-none-elf GCC 15.2.0-1 | 仅下载 |
| TC8 | xPack riscv-none-elf GCC 13.2.0-2 | 旧版 NuttX 工具链，仅下载 |

---

## 编译 SDK

### 编译 RT-Smart SDK

```bash
cd your-k230-rtos-sdk/
k230 download-toolchains rtos
k230 make CONF=k230_canmv_defconfig
```

### 编译 Linux SDK

```bash
cd your-k230-linux-sdk/
k230 download-toolchains linux
k230 make CONF=k230_canmv_defconfig
```

### 编译双系统 SDK（Linux + RT-Smart）

[kendryte/k230_sdk](https://github.com/kendryte/k230_sdk)（大核 RT-Smart + 小核 Linux），
需要 TC1 + TC3，路径与 SDK `Kconfig.toolchain` 中写死的 `/opt/toolchain/...` 一致：

```bash
cd k230_sdk/                                        # 必须在 SDK 根目录执行
k230 download-toolchains dual                       # = TC1 + TC3
mkdir -p toolchain && touch toolchain/.toolchain_ready   # 跳过 SDK 自带的工具链下载（镜像里已有）
k230 make prepare_sourcecode                        # 下载 kmodel / nncase / buildroot dl 等（约 1 GB）
k230 make CONF=k230_canmv_defconfig                 # 不要加 -j，SDK 不支持并行
```

产物在 `output/<CONF>/images/sysimage-sdcard.img`。

> SDK 锁定的 Buildroot 2021.02 有两个 host 包（m4、fakeroot）在本镜像的 glibc 2.35 下编不过。
> 在 SDK 根目录运行 `k230` 时，镜像会自动注入上游 Buildroot LTS 的修复补丁（不修改 SDK 源码），
> 启动时打印 `dual-system SDK detected`。细节见 [compat/README.md](compat/README.md)，
> 关闭用 `K230_SDK_COMPAT=0`。

### 编译 NuttX SDK

NuttX SDK 用 `west`（已内置）+ 裸机工具链（TC5）：

```bash
cd your-k230-nuttx-sdk/          # west 工作区
k230 download-toolchains nuttx
k230 west update                 # 同步组件仓
k230 west build                  # opensbi → nuttx → image，产出 k230-nuttx-sdcard.img
k230 west build --list-def       # 查看可选 board/config
```

容器内 `riscv-none-elf-gcc`（NuttX cmake 自动识别）与 `riscv64-unknown-elf-gcc`（OpenSBI 用，
指向前者的符号链接）都在 PATH，均来自 TC5（xPack GCC 14.3）。

> **从旧版镜像升级的用户**：旧版镜像的 NuttX 工具链是 xPack GCC 13.2。新镜像第一次启动时，
> 如果发现工具链卷里只有 13.2，会自动下载 14.3（约 400 MB，只下一次）并切换过去；
> 13.2 目录保留（现为 TC8），但不再放进 PATH。升级后请执行一次 `k230 west update`，
> 把 NuttX SDK 同步到支持 GCC 14 的版本。确认不再需要 13.2 后，可以手动删除，释放约 1.9 GB：
> `docker run --rm -v k230_toolchains:/t alpine rm -rf /t/xpack-riscv-none-elf-gcc-13.2.0-2`。
> 离线环境可设 `K230_SKIP_TC_MIGRATE=1` 跳过自动下载（此时 NuttX 构建不会有可用的工具链）。

---

## 常用命令

```bash
k230 bash                      # 进入容器交互 shell
k230 make                      # 透传任意命令到容器
k230 pull                      # 手动拉取最新镜像
k230 pull dev                  # 拉取指定版本
```

### Git 与 SSH

`k230` 自动挂载宿主机的 `~/.ssh` 和 `~/.gitconfig`，容器内可直接 `git clone` / `repo sync`。

如宿主机有 git 对象缓存：

```bash
export K230_GIT_MIRROR=/data/git-mirror/repos
k230 bash
repo sync --reference=/data/git-mirror/repos
```

---

## 开发

### 构建

```bash
./build.sh              # git-count + short hash 版本号
./build.sh --no-cache   # 强制完整重建
```

### 项目结构

```
├── k230                 # 宿主端 wrapper 脚本
├── build.sh             # 本地构建脚本
├── docker/Dockerfile    # 镜像定义
├── scripts/
│   ├── entrypoint.sh    # 容器入口（用户创建、SSH、工具链、构建缓存）
│   ├── toolchain.sh     # 工具链下载/校验/安装
│   └── nncase           # 容器内 nncase 构建 CLI（compiler / runtime / kmodel，内部使用）
└── .github/workflows/   # CI：tag push → GHCR + Release
```

### CI/CD

推送 `v*` tag 触发自动构建并发布 GitHub Release：

```bash
git tag v1.0.0 && git push origin v1.0.0
```

---

## License

MIT
