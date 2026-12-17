# ziglings

面向 **Zig 0.17.1** 的中文互动练习工具：64 道故意写坏的习题，覆盖变量、类型、控制流、指针与切片、结构体、错误处理、comptime、内存管理、并发与工程实践。

## 特点

- **64 个练习，13 个章节**：每个练习都有中文背景说明和可运行的断言/输出校验。参考 [zig-course](https://github.com/zigcc/zig-course) 的章节顺序组织。
- **知识铺垫 + 语言背景类比**：首次使用会询问你的编程基础（C/C++、Rust、完全新手、其他语言），并在提示前展示概念铺垫和对应背景的类比，避免“还不知道为什么就这样写”。
- **交互式工作流**：`watch` 自动重新验证；失败界面默认只显示错误，按 `h` 显示/隐藏 Hint、按 `x` 显示/隐藏知识铺垫、按 `a` 显示/隐藏成就、按 `r` 重新验证刷新，并重绘界面。`hint` 单独查看引导式提示，`solution` 对照答案，`reset` 单题重置，`reset --all` 一键清空全部练习与进度。
- **终端反馈**：编译期间显示进度/耗时；练习通过时播放 ASCII 烟花并解锁随进度升级的成就称号；`watch` 下 Ctrl-Z 再 `fg` 会用 `SIGCONT` 重绘当前界面。
- **无外部依赖**：只依赖 Zig 标准库，状态保存在 `.ziglings-state.json`。

## 环境要求

- Zig **0.17.1**。
- 可选：使用 [anyzig](https://github.com/marler8997/anyzig) 自动匹配 `build.zig.zon` 中的 Zig 版本；或通过 `--zig <exe>` / 环境变量 `ZIGLINGS_ZIG` 指定 Zig。

## 快速开始

```sh
# 构建 CLI（产物：zig-out/bin/ziglings）
zig build

# 初始化状态文件并选择语言背景
./zig-out/bin/ziglings init

# 查看练习与进度
./zig-out/bin/ziglings list

# 进入监视模式（stdout 是终端时无命令也会进入 watch）
./zig-out/bin/ziglings watch

# 也可以单独验证当前练习
./zig-out/bin/ziglings run
```

修复练习后，把文件改到验证通过即可自动记录进度。常用命令：

| 命令 | 作用 |
|---|---|
| `ziglings` / `ziglings watch [name]` | 进入 watch 模式，文件变化时自动验证；失败界面按 `h` 提示、`x` 知识铺垫、`a` 成就、`r` 刷新（均可切换并重绘）；非 TTY 输出列表 |
| `ziglings run [name]` | 验证当前或指定练习；失败时只显示错误并提示用 `ziglings hint` 查看帮助 |
| `ziglings list [--unsolved]` | 列出章节、练习与进度 |
| `ziglings hint [name]` | 显示当前练习的知识铺垫、背景类比与提示 |
| `ziglings solution [name]` | 查看参考答案（`--path-only` 只看路径） |
| `ziglings reset [name]` | 恢复单个练习到模板；`reset --all` 恢复全部并清空进度 |
| `ziglings check-all` | 依次验证全部练习（别名 `verify`） |
| `ziglings init [--force]` | 校验工作区并创建/重建状态文件 |
| `ziglings dev check --require-solutions` | 维护者校验 `info.json`、模板、答案与孤立文件 |

全局选项：`--root <dir>`、`--zig <exe>`、`--color auto|always|never`、`--no-color`、`--background c_cpp|rust|beginner|other`、`--timeout-ms <n>`、`--poll-ms <n>`、`--no-auto-advance`。完整说明运行 `ziglings help <command>`。

> `reset --all` 可以恢复整个 `exercises/` 并清空完成进度，即使目录已被删除；不要手动删除 `exercises/`，`init` 不会重建练习目录。

## 练习与验证

`info.json` 为每个练习声明验证模式：

- `test`：运行 `zig test`，通过标准为退出码 0。
- `run`：运行 `zig run`，核对 stdout 与 `expected_output`。
- `build-test`：在练习目录运行 `zig build test`。

每个练习在 `info.json` 中还包含 `hint`、`knowledge`（`why` + 要点）以及 `analogies`（四类语言背景文案）；这些内容也会写入模板/练习文件头部的注释块。`watch` 验证失败时默认隐藏帮助面板，按键和底部提示保持一致：`h` 只切换 Hint，`x` 单独切换知识铺垫（含背景类比），`a` 切换成就面板，`r` 重新验证并刷新界面；各面板互不联动。`run` 失败时不会直接打印提示，可用 `ziglings hint` 查看。

## 项目结构

```text
ziglings/
├── src/          CLI 源码（main/cli/manifest/project/state/verify/watch/term/profile/achievements/fireworks）
├── exercises/    学习者编辑的练习文件
├── templates/    原始模板（reset 来源）
├── solutions/    参考答案（solution 来源）
├── info.json     练习清单与知识/提示文案
├── build.zig     Zig 构建脚本
├── build.zig.zon 包定义（minimum_zig_version = "0.17.1"）
├── LICENSE       GPL-3.0 许可证全文
└── README.md
```

添加或修改练习的流程：先改 `templates/` 与 `exercises/`，再更新 `info.json`，补充 `solutions/`，最后运行：

```sh
zig build
zig build test
./zig-out/bin/ziglings dev check --require-solutions
```

## 致谢与参考

本项目在设计与课程组织上参考了以下项目，练习代码和 CLI 实现为本项目原创：

- [rustlings](https://github.com/rust-lang/rustlings)（MIT License）：交互式练习工具的设计模式参考（坏模板 → 修复 → 验证 → 进度/提示/重置/监视）。
- [zig-course / Zig 语言圣经](https://github.com/zigcc/zig-course)（MIT License），在线阅读：[course.ziglang.cc](https://course.ziglang.cc/)：课程章节顺序与练习主题参考。
- [anyzig](https://github.com/marler8997/anyzig)（MIT License）：推荐使用的 Zig 版本代理工具。
- [Zig 语言及其标准库](https://ziglang.org/)（MIT License）：本项目的目标语言与工具链。

## 许可证

本项目采用 **GPL-3.0-or-later** 许可证发布。

```text
SPDX-License-Identifier: GPL-3.0-or-later
```

完整条款见仓库根目录的 [`LICENSE`](LICENSE)（GNU General Public License v3.0 全文）。重新分发本项目或其修改版本时，请遵守 GPL 的要求：保留版权与许可证声明、附带 `LICENSE` 全文、标明修改，并以相同许可证提供衍生作品。
