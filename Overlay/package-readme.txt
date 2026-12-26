CD Evolved Command Overlay（ベータ）
KF2 の CD コマンドを、覚えずに一覧から選んで入力できる Windows 用の小さなアプリです。

使い方
1. zip をすべて展開し、CDOverlay.exe をダブルクリックします。.NET のインストールは不要です。
2. KF2 の「グラフィック」→「ディスプレイ」を「ボーダレス」にして、CD のサーバーに入ります。
3. KF2 の画面で F10 を押し、コマンドを選んで緑のボタンを押します。
   画面下に say !cdinfo のように入ったら、内容を確かめて Enter を押します。
Esc で小さくなり、× で終了します。

Enter も任せたいとき
「環境設定」の「一般コマンドを即時送信」をオンにすると、Enter も自動で押します（最初はオフ）。
トレーダーの停止や投票などの操作も、確認なしで確定します。
設定を変えるコマンドと管理用のコマンドは、オンでも自動で確定しません。

「Windows によって PC が保護されました」と出たとき
有料の電子署名を付けていないため表示されます。下のページから入手した zip なら、
「詳細情報」→「実行」で起動できます。ファイルが本物かは、同じページの SHA-256 で確かめられます。

知っておくこと
- ゲームのメモリは読まず、ゲームのファイルも変えません。通信もしません。キー入力を送るだけです。
- Steam の利用規約はマクロなどの自動操作を禁じています。このアプリは、ボタンやキーを1回押すごとに
  コマンドを1行入力するだけですが、Valve や Tripwire が認めたものではありません。
  即時送信とクイックキー（Ctrl + 数字）は、自分で Enter を押す使い方よりマクロに近くなります。
  Steam や KF2 のアカウントに影響がないとは保証できません。使うかどうかは自分で判断してください。
- 画面は mod と同じ12言語です。「環境設定」の「言語 / Language」で切り替えられます。
- パスワードは入力しないでください。

消すとき：展開したフォルダーと %LOCALAPPDATA%\CDEvolvedOverlay、
%TEMP%\.net\CDOverlay を削除します。
入手先・説明・ソースコード：https://github.com/ario0814/kf2-cd-evolved

----------------------------------------------------------------------
In English
Pick a CD command from a list and this app types it into Killing Floor 2.
The app is in the same 12 languages as the mod. It follows the display language of Windows; switch under Options > 言語 / Language.
1. Extract the zip and run CDOverlay.exe. No .NET install is needed. It is not code-signed, so Windows may
   warn you: "More info", then "Run anyway".
2. Set KF2 to Borderless, join a CD server, press F10, pick a command, press the green button,
   check the text, then press Enter in game.
If you turn on "Send general commands at once" in Options, the app also presses Enter for you.
It is off by default. Actions such as pausing the trader or voting are then sent without a check.
Commands that change settings and admin commands are never confirmed automatically.
It does not read game memory, change game files or use the network; it only sends key presses.
Steam's agreement forbids macros and other automation. This app types one line per click or key press, but neither
Valve nor Tripwire has approved it. Sending at once and the Ctrl + number shortcuts are closer to a macro than pressing
Enter yourself. There is no guarantee that using the app will not affect your Steam or KF2 account. Use it at your
own discretion.

Free software under GPL-3.0 (LICENSE, NOTICE.md, SOURCE.txt), without any warranty.
Not made, endorsed or supported by Tripwire Interactive or Valve.
