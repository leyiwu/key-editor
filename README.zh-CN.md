<img src="Support/icon.png" width="96" alt="应用图标">

[English](README.md) | **简体中文**

# Key Editor

一个 Mac 菜单栏小工具：**单独按一下 Shift，就在英文和你的第二语言之间切换**，和 Windows 上的习惯一样。它是为中文做的，日文、韩文、俄语等应该也能用（见[其他语言](#其他语言)）。

从 Windows 换到 Mac，最不习惯的就是切换中英文要按 Control+空格。用了 Key Editor：

- 单独按一下 Shift（左右都行），就在中文（或你的第二语言）和英文之间切换。
- 拼音里打了还没上屏的字母，按一下 Shift 会作为英文原样上屏，同时切到英文。在中文状态下打了 hello，按 Shift 得到的就是 hello。
- Shift+字母照常打大写，按住 Shift 点按照常选择文字，按住 Shift 犹豫一下再松开也不会切换。
- 菜单栏 ⇧ 图标 → **按键设置…** 里可以改：用哪个键（左/右 Shift、Control、Option、Command）、做什么（来回切换、只切到英文、只切到第二语言）、按多短才算单击，以及在哪两个输入法之间切。
- 免费开源。不联网，也不记录你打的内容。

需要 macOS 14 或更高版本，在 macOS 26 上开发。

## 安装

**用 Homebrew**

    brew trust --tap leyiwu/tap   # Homebrew 会要求你信任第三方仓库，只需一次
    brew install --cask leyiwu/tap/key-editor

**或者下载**

1. 从[最新发布页](https://github.com/leyiwu/key-editor/releases/latest)下载 `.dmg`。
2. 打开它，把 **Key Editor** 拖到旁边的“应用程序”文件夹里。

**第一次打开**

macOS 第一次不会让你打开这个 App。你会看到一个提示，标题是 **“Key Editor”未打开**（英文系统里是 “Not Opened”），原因是这个 App 没有经过 Apple 公证（公证需要开发者每年付费）。可以放心继续：

1. 点 **完成**（Done），不要点“移到废纸篓”。
2. 打开 系统设置 → 隐私与安全性，滚动到下面，点 **仍要打开**（Open Anyway）。

（也可以在终端里运行：`xattr -dr com.apple.quarantine "/Applications/Key Editor.app"`）

之后会出现一个欢迎窗口，请你允许一项权限：**辅助功能**。App 需要它来察觉你单独按了一下 Shift，并替你按下系统自己的切换输入法快捷键。打开开关后，窗口会立刻显示 **已允许**。

App 切换输入法时，按的是系统设置 → 键盘 → 键盘快捷键 → 输入法 里的 **“选择上一个输入法”**（默认是 Control+空格）。请保持它开着，设置窗口里也会显示它的状态。

## 使用

- 在任何地方单独按一下 Shift。
- 点按菜单栏的 ⇧ 图标，可以 **暂停**、打开 **按键设置…**、开启 **登录时启动**、更改 **语言** 或 **退出**。
- 看不到 ⇧ 图标？在有刘海的 MacBook 上，菜单栏只有摄像头右边能放图标，放不下的会被 macOS 藏起来，最新启动的最先被藏。从“应用程序”或聚焦搜索再打开一次 Key Editor，就会弹出 **按键设置**，里面也有 **登录时启动**、**暂停** 和 **退出**。想让图标回来，就腾点位置：按住 ⌘，把用不着的系统图标拖出菜单栏。
- 暂停时完全不监听键盘。

## 其他语言

Key Editor 会自动选第二语言：先找输入法（中文、日文、韩文、越南文、印地语等），再找其他字母的键盘布局（俄语、乌克兰语、希腊语、希伯来语、阿拉伯语、泰语等）。有好几个时，按 系统设置 → 通用 → 语言与地区 里的顺序选。想用另一个，就在 **按键设置…** 里手动选。动作的名字会跟着变，比如“切换日语/英文”。

目前手动实测过的只有简体拼音加 Canadian 布局。其他语言应该也能照样切换，但还没上屏的文字怎么处理，由那个输入法决定：比如日文，上屏的多半是假名，而不是你打的字母。如果你的语言用起来有问题，欢迎[提 issue](https://github.com/leyiwu/key-editor/issues)。

## 需要知道的

- **第三方输入法**：搜狗、微信输入法、鼠须管等自带 Shift 切换。如果同时用，会切两次。这时在按键设置里删掉 Shift 那两行，或者暂停 Key Editor。
- **密码框**：macOS 在密码框里会屏蔽按键监听，Shift 在这里不起作用（密码框本来也只能输入英文）。
- **三个以上输入法**：App 会先试系统快捷键，如果到的不是目标输入法，再直接选中目标。
- **隐私**：App 只看修饰键的按下和松开，以及“中间是否按了别的键”，从不记录按了什么。日志在 `~/Library/Logs/KeyEditor/app.log`，只写单击了哪个键、从哪个输入法切到哪个，不会离开你的 Mac。

## 卸载

1. 点按菜单栏 ⇧ 图标，或者再打开一次 Key Editor，用它的 **按键设置** 窗口。如果开着 **登录时启动**，先关掉，再选 **退出**。
2. 删除 App。可以把 **Key Editor** 从“应用程序”拖进废纸篓；如果是用 Homebrew 安装的：

       brew uninstall --cask --zap key-editor

3. 去掉权限：系统设置 → 隐私与安全性 → 辅助功能，选中它，点 **−**。或者在终端里运行：

       tccutil reset Accessibility org.keyeditor.app

4. 如果没有用 `--zap`，再删除日志文件夹 `~/Library/Logs/KeyEditor` 和偏好设置文件 `~/Library/Preferences/org.keyeditor.app.plist`。

## 开发者

从源码构建、工作原理、实测过的系统行为和调试方法见 [DEVELOPING.md](DEVELOPING.md)。

## 许可

MIT，见 [LICENSE](LICENSE)。
