# Codex CLI 远程登录自动化工具

[English](./README.md) | 简体中文

这是一个零依赖的 Bash 脚本，用于通过优雅的 SSH 隧道（SSH Tunnel），在远程服务器（尤其是无图形界面的 Headless 环境）上无缝完成 [Codex CLI](https://github.com/openai/codex-cli) 的登录认证。

## 痛点是什么？

在远程虚拟机 (VM) 或 VPS 上使用 Codex CLI 时，运行 `codex login` 需要依赖本地浏览器的 OAuth 授权流。认证完成后，浏览器会尝试把授权 Token 回调给 `http://localhost:1455`。因为你的浏览器跑在“本地”机器上，而监听 `1455` 端口的 Codex 进程跑在“远程”机器上，这会导致回调失败，报出状态不匹配（State Mismatch）或“Bad Request”错误。

虽然网上有其他方案（例如：在本地登录生成配置，打成 `.tar.gz` 压缩包，再 SCP 复制到远程服务器覆盖），但这些方法**非常繁琐**、**需要纯手动操作**，而且如果处理不当，传输携带有 Token 的压缩包也存在安全隐患。

## 优雅的解决方案

本脚本基于原生网络隧道技术实现了全自动登录。它完全在你的 **本地电脑** 上运行，只需这一步操作就能完成一切：

1. 自动连接远程服务器，清理掉残留卡死的 `codex` 进程。
2. 在后台静默建立 SSH 隧道，将你本地的 `1455` 端口映射到远程服务器的 `1455` 端口。
3. 自动在远程服务器上触发 `codex login`，并在本地终端为你打印出授权链接。
4. **最巧妙的一步**：当你点击链接并在浏览器完成登录后，流量会沿着 SSH 隧道安全地回传给远程服务器的 Codex 进程，瞬间完成登录认证。
5. 脚本结束后（无论是登录成功还是按了 `Ctrl+C`），自动清理并关闭后台 SSH 隧道。没有多余进程残留，无需手动转发端口！

## 运行环境

- 你有目标远程服务器的 SSH 访问权限。
- 目标远程服务器上已经安装了 `codex` CLI (Copilot CLI 工具)。

## 安装

直接在本地机器上下载脚本并赋予执行权限：

```bash
git clone https://github.com/yourusername/codex-remote-login.git
cd codex-remote-login
chmod +x codex-remote-login.sh
```

## 使用方法

在你的 **本地终端** 运行，传入你的 SSH 连接目标：

```bash
./codex-remote-login.sh <ssh_目标>
```

### 示例

使用常规用户和 IP：
```bash
./codex-remote-login.sh ubuntu@192.168.1.100
```

使用 `~/.ssh/config` 中配置的本地别名（推荐）：
```bash
./codex-remote-login.sh my-dev-server
```

指定特定的 SSH 私钥：
```bash
./codex-remote-login.sh -i ~/.ssh/my_private_key root@example.com
```

## 原理浅析

本脚本做了这 4 件微小的工作：
1. `ssh <target> "pkill -f codex"`：防止之前由于打断登录带来的状态报错。
2. `ssh -M -S <socket> -fnNT -L 1455:127.0.0.1:1455 <target>`：使用 UNIX Socket (ControlMaster) 在后台开启一个安全的本地到远程的临时隧道。
3. `ssh -t <target> "codex login"`：开启交互式终端供你查看返回的 URL 链接。
4. `trap cleanup EXIT`：利用 trap 捕获脚本的退出信号，通过 Control Socket 一键关闭那条后台隧道。
