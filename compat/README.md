# compat/ — SDK 兼容补丁

镜像构建时整体拷贝到 `/opt/k230-compat/`，由 `scripts/entrypoint.sh` 在运行时按需启用。
**不修改用户的 SDK 源码树。**

## buildroot-2021.02/

双系统 SDK（[kendryte/k230_sdk](https://github.com/kendryte/k230_sdk)，Linux + RT-Smart）
的小核 rootfs 用的是 Buildroot **2021.02-git**（commit `9d1d4818c39d97ad7a1cdf6e075b9acae6dfff71`，
v1.0.1 ~ v2.1 所有发布版本都是同一个提交）。SDK 官方 Dockerfile 基于 Ubuntu 20.04（glibc 2.31），
而本镜像是 Ubuntu 22.04（glibc 2.35），有两个 **host** 包编不过：

| 包 | 现象 | 补丁 |
|---|---|---|
| host-m4 1.4.18 | `c-stack.c: missing binary operator before token "("`（glibc 2.34 起 `SIGSTKSZ` 不再是常量） | `m4/0003-c-stack-stop-using-SIGSTKSZ.patch` |
| host-fakeroot 1.25.3 | glibc 2.33 移除了 `_STAT_VER` / `__xstat` 等 | `fakeroot/0002..0004-*.patch` |

补丁原样取自上游 Buildroot **2021.02.12 LTS** 的 `package/<pkg>/`（上游自己对 2021.02 分支的 backport），
未做任何修改。

### 注入方式

entrypoint 检测到 `/workspace` 是双系统 SDK 根目录时，导出：

```
MAKEFLAGS='BR2_GLOBAL_PATCH_DIR=$$(TOPDIR)/../package/patches\ /opt/k230-compat/buildroot-2021.02'
```

- `MAKEFLAGS` 中的变量定义等同命令行变量：穿透 SDK → buildroot-ext → buildroot 三层 make，并覆盖 `.config` 里的值。
- 命令行变量是**替换**而非追加，所以要把 SDK 自己的值 `$(TOPDIR)/../package/patches`（所有 buildroot defconfig 一致）放在前面。
- `$$` 让 `$(TOPDIR)` 留到 buildroot 内部才展开（= buildroot 源码目录）。

### 作用域（刻意收窄）

这个版本的 Buildroot 只按 `<dir>/<包名>/` 查找补丁，**不支持按版本子目录**；若补丁漏到别的 SDK
（更新的 Buildroot，m4/fakeroot 版本不同）会打补丁失败。所以只有同时满足下列条件才注入：

1. `/workspace/repo.mak` 与 `/workspace/src/little/buildroot-ext/Makefile` 存在（即从 SDK 根目录运行 `k230`）；
2. 该 Makefile 的 `BR2_VERSION` 精确等于 `9d1d4818…`；
3. `src/little/buildroot-ext/configs/*_defconfig` 都恰好有一行 `BR2_GLOBAL_PATCH_DIR="$(TOPDIR)/../package/patches"`。

关闭：`K230_SDK_COMPAT=0 k230 make ...`

注意：若通过 `make buildroot-menuconfig` 把 `BR2_GLOBAL_PATCH_DIR` 改成了别的值，注入会把它覆盖回 SDK 默认值；
这种情况请设 `K230_SDK_COMPAT=0`，并自行把本目录加进你的 `BR2_GLOBAL_PATCH_DIR`。
